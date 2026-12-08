// Copyright 2025-2026 Google LLC
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     https://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

package com.google.apigee.callouts;

import com.apigee.flow.execution.Action;
import com.apigee.flow.execution.ExecutionContext;
import com.apigee.flow.execution.ExecutionResult;
import com.apigee.flow.execution.spi.Execution;
import com.apigee.flow.message.MessageContext;
import dev.cel.common.CelAbstractSyntaxTree;
import dev.cel.common.CelOptions;
import dev.cel.common.CelValidationException;
import dev.cel.common.types.SimpleType;
import dev.cel.compiler.CelCompiler;
import dev.cel.compiler.CelCompilerBuilder;
import dev.cel.compiler.CelCompilerFactory;
import dev.cel.parser.CelStandardMacro;
import dev.cel.runtime.CelEvaluationException;
import dev.cel.runtime.CelRuntime;
import dev.cel.runtime.CelRuntimeFactory;
import java.io.PrintWriter;
import java.io.StringWriter;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeSet;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.ConcurrentLinkedQueue;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Thread-safe Apigee Java Callout that evaluates Common Expression Language (CEL) expressions.
 *
 * <p>Compatible with both Apigee X and Apigee Hybrid with default JVM permissions (no network
 * sockets, filesystem I/O, or custom security policy file required).
 *
 * <p>Security note: Do not bind untrusted client input (headers, query parameters, or request
 * payloads) to the {@code expression} property. Dynamic expressions should only be read from
 * trusted configuration sources such as PropertySets, KVMs, or API Product attributes.
 */
public class CelEvaluator implements Execution {

  private static final String PUBLIC_ERROR_CODE_VAR = "cel_error_code";
  private static final String PRIVATE_ERROR_VAR = "private.cel_error";
  private static final String PRIVATE_STACKTRACE_VAR = "private.cel_stacktrace";

  private static final int MAX_CACHE_SIZE = 1000;
  private static final int MAX_EXPRESSION_LENGTH = 4096;
  private static final int MAX_PARSE_RECURSION_DEPTH = 64;
  private static final int MAX_COMPREHENSION_ITERATIONS = 1000;
  private static final int MAX_TEMPLATE_PASSES = 10;

  private static final Object NULL_SENTINEL = new Object();
  private static final Pattern INNERMOST_TEMPLATE_PATTERN = Pattern.compile("\\{([^{}]+)\\}");
  private static final Pattern DYNAMIC_VAR_SPEC_PATTERN =
      Pattern.compile("^\\{[A-Za-z0-9._-]+\\}$");

  private static final CelOptions CEL_OPTIONS =
      CelOptions.current()
          .maxExpressionCodePointSize(MAX_EXPRESSION_LENGTH)
          .maxParseRecursionDepth(MAX_PARSE_RECURSION_DEPTH)
          .comprehensionMaxIterations(MAX_COMPREHENSION_ITERATIONS)
          .errorOnDuplicateMapKeys(true)
          .enableShortCircuiting(true)
          .build();

  private static final CelRuntime CEL_RUNTIME =
      CelRuntimeFactory.standardCelRuntimeBuilder().setOptions(CEL_OPTIONS).build();

  private static final ConcurrentHashMap<String, CelRuntime.Program> PROGRAM_CACHE =
      new ConcurrentHashMap<>();
  private static final ConcurrentLinkedQueue<String> CACHE_ORDER = new ConcurrentLinkedQueue<>();

  private final String outputVariable;
  private final String expressionSpec;
  private final boolean expressionIsDynamic;
  private final List<VarBinding> inputVarBindings;
  private final List<TemplateBinding> inputTemplateBindings;
  private final int expectedInputCount;
  private final CelCompiler celCompiler;
  private final CelRuntime.Program staticProgram;
  private final String staticVarKey;

  private static final class VarBinding {
    final String celVarSpec;
    final String apigeeVarSpec;
    final boolean celVarDynamic;
    final boolean apigeeVarDynamic;

    VarBinding(String celVarSpec, String apigeeVarSpec) {
      this.celVarSpec = celVarSpec;
      this.apigeeVarSpec = apigeeVarSpec;
      this.celVarDynamic = isDynamicVarSpec(celVarSpec);
      this.apigeeVarDynamic = isDynamicVarSpec(apigeeVarSpec);
    }
  }

  private static final class CompiledTemplate {
    final String rawTemplate;
    final boolean nested;
    final String[] literals;
    final String[] varNames;

    CompiledTemplate(String rawTemplate) {
      this.rawTemplate = rawTemplate;
      if (hasNestedBraces(rawTemplate)) {
        this.nested = true;
        this.literals = null;
        this.varNames = null;
        return;
      }

      List<String> literalList = new ArrayList<>();
      List<String> varList = new ArrayList<>();
      Matcher matcher = INNERMOST_TEMPLATE_PATTERN.matcher(rawTemplate);
      int cursor = 0;
      while (matcher.find()) {
        literalList.add(rawTemplate.substring(cursor, matcher.start()));
        varList.add(matcher.group(1));
        cursor = matcher.end();
      }
      literalList.add(rawTemplate.substring(cursor));

      this.nested = false;
      this.literals = literalList.toArray(new String[0]);
      this.varNames = varList.toArray(new String[0]);
    }

    String resolve(MessageContext messageContext, Map<String, Object> varCache) {
      if (nested) {
        return resolveNestedTemplate(rawTemplate, messageContext, varCache);
      }
      if (varNames.length == 0) {
        return rawTemplate;
      }
      StringBuilder sb = new StringBuilder(rawTemplate.length() + 16);
      for (int i = 0; i < varNames.length; i++) {
        sb.append(literals[i]);
        Object varValue = getCachedVariable(messageContext, varCache, varNames[i]);
        if (varValue != null) {
          sb.append(varValue);
        } else {
          sb.append('{').append(varNames[i]).append('}');
        }
      }
      sb.append(literals[varNames.length]);
      return sb.toString();
    }
  }

  private static final class TemplateBinding {
    final String keySpec;
    final boolean keyDynamic;
    final CompiledTemplate template;

    TemplateBinding(String keySpec, String rawTemplate) {
      this.keySpec = keySpec;
      this.keyDynamic = isDynamicVarSpec(keySpec);
      this.template = new CompiledTemplate(rawTemplate);
    }
  }

  public CelEvaluator(Map<String, String> properties) {
    Map<String, String> props = (properties != null) ? properties : Collections.emptyMap();

    this.outputVariable = getOptionalProperty(props, "output-variable", "cel_result");
    this.expressionSpec = getRequiredProperty(props, "expression");
    this.expressionIsDynamic = isDynamicVarSpec(this.expressionSpec);

    String inputVarsStr = getOptionalProperty(props, "input-variables", "");
    String inputTemplatesStr = getOptionalProperty(props, "input-templates", "");

    boolean configStatic = true;
    TreeSet<String> staticVars = new TreeSet<>();
    CelCompilerBuilder compilerBuilder = newCompilerBuilder();

    // Pre-parse input-variables ("varName" or "celVar:apigeeFlowVar") once at initialization.
    List<VarBinding> parsedVars = new ArrayList<>();
    if (!inputVarsStr.isEmpty()) {
      for (String rawEntry : inputVarsStr.split(",")) {
        String entry = rawEntry.trim();
        if (entry.isEmpty()) {
          continue;
        }
        String[] parts = entry.split(":", 2);
        String celVarSpec = parts[0].trim();
        String apigeeVarSpec = (parts.length == 2) ? parts[1].trim() : celVarSpec;
        if (celVarSpec.isEmpty() || apigeeVarSpec.isEmpty()) {
          continue;
        }
        VarBinding binding = new VarBinding(celVarSpec, apigeeVarSpec);
        parsedVars.add(binding);
        if (binding.celVarDynamic || celVarSpec.contains("{")) {
          configStatic = false;
        } else if (staticVars.add(celVarSpec)) {
          compilerBuilder.addVar(celVarSpec, SimpleType.DYN);
        }
      }
    }
    this.inputVarBindings = Collections.unmodifiableList(parsedVars);

    // Pre-parse and pre-compile input-templates ("celVar:template with {flow.var}").
    // Literal commas inside a template can be escaped as "\,".
    List<TemplateBinding> parsedTemplates = new ArrayList<>();
    if (!inputTemplatesStr.isEmpty()) {
      for (String pair : splitUnescapedCommas(inputTemplatesStr)) {
        String[] parts = pair.split(":", 2);
        if (parts.length == 2) {
          String keySpec = parts[0].trim();
          String rawTemplate = parts[1].trim();
          if (keySpec.isEmpty()) {
            continue;
          }
          TemplateBinding binding = new TemplateBinding(keySpec, rawTemplate);
          parsedTemplates.add(binding);
          if (binding.keyDynamic || keySpec.contains("{")) {
            configStatic = false;
          } else if (staticVars.add(keySpec)) {
            compilerBuilder.addVar(keySpec, SimpleType.DYN);
          }
        }
      }
    }
    this.inputTemplateBindings = Collections.unmodifiableList(parsedTemplates);
    this.expectedInputCount = this.inputVarBindings.size() + this.inputTemplateBindings.size();

    if (configStatic) {
      this.celCompiler = compilerBuilder.build();
      this.staticVarKey = String.join(",", staticVars);

      if (!this.expressionIsDynamic) {
        if (this.expressionSpec.length() > MAX_EXPRESSION_LENGTH) {
          throw new IllegalArgumentException(
              "CEL expression exceeds maximum length of "
                  + MAX_EXPRESSION_LENGTH
                  + " characters.");
        }
        try {
          CelAbstractSyntaxTree ast = this.celCompiler.compile(this.expressionSpec).getAst();
          this.staticProgram = CEL_RUNTIME.createProgram(ast);
        } catch (Exception e) {
          throw new IllegalArgumentException(
              "Static CEL compilation failed: " + e.getMessage(), e);
        }
      } else {
        this.staticProgram = null;
      }
    } else {
      this.celCompiler = null;
      this.staticVarKey = null;
      this.staticProgram = null;
    }
  }

  private static String getRequiredProperty(Map<String, String> props, String name) {
    String value = props.get(name);
    if (value == null || value.trim().isEmpty()) {
      throw new IllegalStateException(String.format("'%s' property is required.", name));
    }
    return value.trim();
  }

  private static String getOptionalProperty(
      Map<String, String> props, String name, String defaultValue) {
    String value = props.get(name);
    if (value == null || value.trim().isEmpty()) {
      return defaultValue;
    }
    return value.trim();
  }

  private static boolean isDynamicVarSpec(String spec) {
    return DYNAMIC_VAR_SPEC_PATTERN.matcher(spec).matches();
  }

  private static List<String> splitUnescapedCommas(String input) {
    List<String> parts = new ArrayList<>();
    StringBuilder current = new StringBuilder(input.length());
    for (int i = 0; i < input.length(); i++) {
      char c = input.charAt(i);
      if (c == '\\' && i + 1 < input.length()) {
        char next = input.charAt(i + 1);
        if (next == ',' || next == '\\') {
          current.append(next);
          i++;
          continue;
        }
      }
      if (c == ',') {
        parts.add(current.toString());
        current.setLength(0);
      } else {
        current.append(c);
      }
    }
    parts.add(current.toString());
    return parts;
  }

  private static boolean hasNestedBraces(String template) {
    int depth = 0;
    for (int i = 0; i < template.length(); i++) {
      char c = template.charAt(i);
      if (c == '{') {
        depth++;
        if (depth > 1) {
          return true;
        }
      } else if (c == '}' && depth > 0) {
        depth--;
      }
    }
    return false;
  }

  private static Object getCachedVariable(
      MessageContext messageContext, Map<String, Object> varCache, String name) {
    Object cached = varCache.get(name);
    if (cached != null) {
      return cached == NULL_SENTINEL ? null : cached;
    }
    Object value = messageContext.getVariable(name);
    varCache.put(name, value != null ? value : NULL_SENTINEL);
    return value;
  }

  private static String resolveDynamicVar(
      String spec, MessageContext messageContext, Map<String, Object> varCache) {
    String varName = spec.substring(1, spec.length() - 1);
    Object value = getCachedVariable(messageContext, varCache, varName);
    if (value == null) {
      throw new IllegalStateException(
          String.format("Context variable '%s' not found.", varName));
    }
    return value.toString();
  }

  private static String resolveNestedTemplate(
      String template, MessageContext messageContext, Map<String, Object> varCache) {
    String current = template;
    for (int i = 0; i < MAX_TEMPLATE_PASSES; i++) {
      Matcher matcher = INNERMOST_TEMPLATE_PATTERN.matcher(current);
      if (!matcher.find()) {
        return current;
      }

      matcher.reset();
      StringBuilder sb = new StringBuilder(current.length() + 16);
      boolean changedInPass = false;

      while (matcher.find()) {
        String varName = matcher.group(1);
        Object varValue = getCachedVariable(messageContext, varCache, varName);
        if (varValue != null) {
          matcher.appendReplacement(sb, Matcher.quoteReplacement(varValue.toString()));
          changedInPass = true;
        }
      }
      matcher.appendTail(sb);

      if (!changedInPass) {
        return current;
      }
      current = sb.toString();
    }
    return current;
  }

  private static String buildSortedVarKey(Map<String, Object> inputValues) {
    if (inputValues.isEmpty()) {
      return "";
    }
    TreeSet<String> sortedKeys = new TreeSet<>(inputValues.keySet());
    return String.join(",", sortedKeys);
  }

  private static CelCompilerBuilder newCompilerBuilder() {
    return CelCompilerFactory.standardCelCompilerBuilder()
        .setOptions(CEL_OPTIONS)
        .setStandardMacros(CelStandardMacro.STANDARD_MACROS);
  }

  private CelRuntime.Program getOrCompileDynamicProgram(
      String expression, Map<String, Object> inputValues)
      throws CelValidationException, CelEvaluationException {
    if (expression.length() > MAX_EXPRESSION_LENGTH) {
      throw new IllegalArgumentException(
          "CEL expression exceeds maximum length of " + MAX_EXPRESSION_LENGTH + " characters.");
    }

    String varKey = (this.staticVarKey != null) ? this.staticVarKey : buildSortedVarKey(inputValues);
    String cacheKey = expression + "::" + varKey;

    CelRuntime.Program cached = PROGRAM_CACHE.get(cacheKey);
    if (cached != null) {
      return cached;
    }

    CelCompiler compiler = this.celCompiler;
    if (compiler == null) {
      CelCompilerBuilder builder = newCompilerBuilder();
      for (String key : inputValues.keySet()) {
        builder.addVar(key, SimpleType.DYN);
      }
      compiler = builder.build();
    }

    CelAbstractSyntaxTree ast = compiler.compile(expression).getAst();
    CelRuntime.Program compiled = CEL_RUNTIME.createProgram(ast);

    CelRuntime.Program existing = PROGRAM_CACHE.putIfAbsent(cacheKey, compiled);
    if (existing != null) {
      return existing;
    }

    CACHE_ORDER.offer(cacheKey);
    while (PROGRAM_CACHE.size() > MAX_CACHE_SIZE) {
      String oldestKey = CACHE_ORDER.poll();
      if (oldestKey == null) {
        break;
      }
      PROGRAM_CACHE.remove(oldestKey);
    }
    return compiled;
  }

  private static String classifyErrorCode(Throwable t) {
    if (t instanceof CelValidationException) {
      return "CEL_COMPILATION_ERROR";
    }
    if (t instanceof CelEvaluationException) {
      return "CEL_EVALUATION_ERROR";
    }
    if (t instanceof IllegalArgumentException || t instanceof IllegalStateException) {
      return "CEL_CONFIGURATION_ERROR";
    }
    return "CEL_EXECUTION_ERROR";
  }

  private static String getStackTrace(Throwable t) {
    StringWriter sw = new StringWriter();
    PrintWriter pw = new PrintWriter(sw);
    t.printStackTrace(pw);
    return sw.toString();
  }

  @Override
  public ExecutionResult execute(MessageContext messageContext, ExecutionContext executionContext) {
    try {
      Map<String, Object> varCache = new HashMap<>(Math.max(4, expectedInputCount * 2));
      Map<String, Object> inputValues = new HashMap<>(Math.max(4, expectedInputCount * 2));

      for (int i = 0; i < inputVarBindings.size(); i++) {
        VarBinding binding = inputVarBindings.get(i);
        String celVarName =
            binding.celVarDynamic
                ? resolveDynamicVar(binding.celVarSpec, messageContext, varCache)
                : binding.celVarSpec;
        String apigeeVarName =
            binding.apigeeVarDynamic
                ? resolveDynamicVar(binding.apigeeVarSpec, messageContext, varCache)
                : binding.apigeeVarSpec;

        if (!celVarName.isEmpty() && !apigeeVarName.isEmpty()) {
          Object value = getCachedVariable(messageContext, varCache, apigeeVarName);
          inputValues.put(celVarName, value != null ? value : "");
        }
      }

      for (int i = 0; i < inputTemplateBindings.size(); i++) {
        TemplateBinding binding = inputTemplateBindings.get(i);
        String key =
            binding.keyDynamic
                ? resolveDynamicVar(binding.keySpec, messageContext, varCache)
                : binding.keySpec;
        if (!key.isEmpty()) {
          String resolved = binding.template.resolve(messageContext, varCache);
          inputValues.put(key, resolved != null ? resolved : "");
        }
      }

      CelRuntime.Program program = this.staticProgram;
      if (program == null) {
        String expression =
            this.expressionIsDynamic
                ? resolveDynamicVar(this.expressionSpec, messageContext, varCache)
                : this.expressionSpec;
        program = getOrCompileDynamicProgram(expression, inputValues);
      }

      Object result = program.eval(inputValues);
      messageContext.setVariable(this.outputVariable, result);

      return ExecutionResult.SUCCESS;
    } catch (Exception e) {
      messageContext.setVariable(PUBLIC_ERROR_CODE_VAR, classifyErrorCode(e));
      messageContext.setVariable(
          PRIVATE_ERROR_VAR,
          e.getMessage() != null ? e.getMessage() : e.getClass().getSimpleName());
      messageContext.setVariable(PRIVATE_STACKTRACE_VAR, getStackTrace(e));
      return new ExecutionResult(e, Action.ABORT);
    }
  }
}
