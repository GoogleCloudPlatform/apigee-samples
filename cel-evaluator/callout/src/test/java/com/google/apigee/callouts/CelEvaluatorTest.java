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

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertNotNull;
import static org.junit.Assert.assertThrows;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.apigee.flow.execution.Action;
import com.apigee.flow.execution.ExecutionContext;
import com.apigee.flow.execution.ExecutionResult;
import com.apigee.flow.message.MessageContext;
import java.util.HashMap;
import java.util.Map;
import org.junit.Before;
import org.junit.Test;

public class CelEvaluatorTest {

  private MessageContext messageContext;
  private ExecutionContext executionContext;

  @Before
  public void setUp() {
    messageContext = mock(MessageContext.class);
    executionContext = mock(ExecutionContext.class);
  }

  @Test
  public void testSimpleMath() {
    Map<String, String> properties = new HashMap<>();
    properties.put("expression", "2 + 2");

    CelEvaluator evaluator = new CelEvaluator(properties);
    ExecutionResult result = evaluator.execute(messageContext, executionContext);

    assertEquals(ExecutionResult.SUCCESS, result);
    verify(messageContext).setVariable("cel_result", 4L);
  }

  @Test
  public void testNullPropertiesThrowsIllegalState() {
    assertThrows(IllegalStateException.class, () -> new CelEvaluator(null));
  }

  @Test
  public void testInputVariables() {
    Map<String, String> properties = new HashMap<>();
    properties.put("expression", "x * 2");
    properties.put("input-variables", "x");

    when(messageContext.getVariable("x")).thenReturn(5);

    CelEvaluator evaluator = new CelEvaluator(properties);
    ExecutionResult result = evaluator.execute(messageContext, executionContext);

    assertEquals(ExecutionResult.SUCCESS, result);
    verify(messageContext).setVariable("cel_result", 10L);
  }

  @Test
  public void testInputVariableAliasing() {
    Map<String, String> properties = new HashMap<>();
    properties.put("input-variables", "user_agent:request.header.User-Agent");
    properties.put("input-templates", "greeting:Hello {sample.name}");
    properties.put("expression", "size(user_agent) > 0 && greeting.startsWith(\"Hello\")");
    properties.put("output-variable", "cel_result");

    when(messageContext.getVariable("request.header.User-Agent")).thenReturn("curl/8.5.0");
    when(messageContext.getVariable("sample.name")).thenReturn("ApigeeUser");

    CelEvaluator evaluator = new CelEvaluator(properties);
    ExecutionResult result = evaluator.execute(messageContext, executionContext);

    assertEquals(ExecutionResult.SUCCESS, result);
    verify(messageContext).setVariable("cel_result", true);
  }

  @Test
  public void testMissingAliasedVariableDefaultsToEmptyString() {
    Map<String, String> properties = new HashMap<>();
    properties.put("input-variables", "user_agent:request.header.User-Agent");
    properties.put("input-templates", "greeting:Hello {sample.name}");
    properties.put("expression", "size(user_agent) > 0 && greeting.startsWith(\"Hello\")");

    when(messageContext.getVariable("request.header.User-Agent")).thenReturn(null);
    when(messageContext.getVariable("sample.name")).thenReturn("World");

    CelEvaluator evaluator = new CelEvaluator(properties);
    ExecutionResult result = evaluator.execute(messageContext, executionContext);

    assertEquals(ExecutionResult.SUCCESS, result);
    verify(messageContext).setVariable("cel_result", false);
  }

  @Test
  public void testMessageContextReadsAreMemoizedPerRequest() {
    Map<String, String> properties = new HashMap<>();
    properties.put("input-variables", "name:sample.name");
    properties.put("input-templates", "greeting:Hello {sample.name} ({sample.name})");
    properties.put("expression", "name == 'Alice' && greeting == 'Hello Alice (Alice)'");

    when(messageContext.getVariable("sample.name")).thenReturn("Alice");

    CelEvaluator evaluator = new CelEvaluator(properties);
    ExecutionResult result = evaluator.execute(messageContext, executionContext);

    assertEquals(ExecutionResult.SUCCESS, result);
    verify(messageContext).setVariable("cel_result", true);
    verify(messageContext, times(1)).getVariable("sample.name");
  }

  @Test
  public void testStringOperations() {
    Map<String, String> properties = new HashMap<>();
    properties.put("expression", "'hello'.startsWith('h')");

    CelEvaluator evaluator = new CelEvaluator(properties);
    ExecutionResult result = evaluator.execute(messageContext, executionContext);

    assertEquals(ExecutionResult.SUCCESS, result);
    verify(messageContext).setVariable("cel_result", true);
  }

  @Test
  public void testMultipleInputs() {
    Map<String, String> properties = new HashMap<>();
    properties.put("expression", "first + ' ' + last");
    properties.put("input-variables", "first, last");

    when(messageContext.getVariable("first")).thenReturn("John");
    when(messageContext.getVariable("last")).thenReturn("Doe");

    CelEvaluator evaluator = new CelEvaluator(properties);
    ExecutionResult result = evaluator.execute(messageContext, executionContext);

    assertEquals(ExecutionResult.SUCCESS, result);
    verify(messageContext).setVariable("cel_result", "John Doe");
  }

  @Test
  public void testStaticErrorHandling() {
    Map<String, String> properties = new HashMap<>();
    properties.put("expression", "undeclared_var + 1");

    assertThrows(IllegalArgumentException.class, () -> new CelEvaluator(properties));
  }

  @Test
  public void testDynamicErrorHandlingUsesPrivateDiagnosticsAndCause() {
    Map<String, String> properties = new HashMap<>();
    properties.put("expression", "{expr_var}");
    properties.put("input-variables", "expr_var");

    CelEvaluator evaluator = new CelEvaluator(properties);

    when(messageContext.getVariable("expr_var")).thenReturn("invalid_syntax +");

    ExecutionResult result = evaluator.execute(messageContext, executionContext);

    assertFalse(result.isSuccess());
    assertEquals(Action.ABORT, result.getAction());
    assertNotNull(result.getCause());
    verify(messageContext).setVariable("cel_error_code", "CEL_COMPILATION_ERROR");
    verify(messageContext).setVariable(eq("private.cel_error"), anyString());
    verify(messageContext).setVariable(eq("private.cel_stacktrace"), anyString());
    verify(messageContext, never()).setVariable(eq("cel_stacktrace"), anyString());
  }

  @Test
  public void testOversizedDynamicExpressionRejected() {
    Map<String, String> properties = new HashMap<>();
    properties.put("expression", "{expr_var}");

    CelEvaluator evaluator = new CelEvaluator(properties);

    StringBuilder huge = new StringBuilder();
    for (int i = 0; i < 5000; i++) {
      huge.append('a');
    }
    when(messageContext.getVariable("expr_var")).thenReturn(huge.toString());

    ExecutionResult result = evaluator.execute(messageContext, executionContext);

    assertFalse(result.isSuccess());
    assertEquals(Action.ABORT, result.getAction());
    verify(messageContext).setVariable("cel_error_code", "CEL_CONFIGURATION_ERROR");
  }

  @Test
  public void testComprehensionIterationLimitEnforced() {
    Map<String, String> properties = new HashMap<>();
    // 40 * 40 = 1600 iterations exceeds MAX_COMPREHENSION_ITERATIONS (1000)
    String list = "[1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40]";
    properties.put("expression", list + ".all(x, " + list + ".all(y, x + y > 0))");

    CelEvaluator evaluator = new CelEvaluator(properties);
    ExecutionResult result = evaluator.execute(messageContext, executionContext);

    assertFalse(result.isSuccess());
    assertEquals(Action.ABORT, result.getAction());
    verify(messageContext).setVariable("cel_error_code", "CEL_EVALUATION_ERROR");
  }

  @Test
  public void testDynamicExpressionCacheReuse() {
    Map<String, String> properties = new HashMap<>();
    properties.put("expression", "{expr_var}");
    properties.put("input-variables", "x");

    CelEvaluator evaluator = new CelEvaluator(properties);

    when(messageContext.getVariable("expr_var")).thenReturn("x + 1");
    when(messageContext.getVariable("x")).thenReturn(10);

    assertEquals(ExecutionResult.SUCCESS, evaluator.execute(messageContext, executionContext));
    assertEquals(ExecutionResult.SUCCESS, evaluator.execute(messageContext, executionContext));
    verify(messageContext, times(2)).setVariable("cel_result", 11L);
  }

  @Test
  public void testCustomOutputVar() {
    Map<String, String> properties = new HashMap<>();
    properties.put("expression", "1+1");
    properties.put("output-variable", "my_output");

    CelEvaluator evaluator = new CelEvaluator(properties);
    evaluator.execute(messageContext, executionContext);

    verify(messageContext).setVariable("my_output", 2L);
  }

  @Test
  public void testInputTemplates() {
    Map<String, String> properties = new HashMap<>();
    properties.put("expression", "greeting + ' ' + name");
    properties.put("input-templates", "greeting:Hello, name:{user_name}");

    when(messageContext.getVariable("user_name")).thenReturn("Alice");

    CelEvaluator evaluator = new CelEvaluator(properties);
    ExecutionResult result = evaluator.execute(messageContext, executionContext);

    assertEquals(ExecutionResult.SUCCESS, result);
    verify(messageContext).setVariable("cel_result", "Hello Alice");
  }

  @Test
  public void testNestedTemplateResolution() {
    Map<String, String> properties = new HashMap<>();
    properties.put("expression", "val == 'resolved-value'");
    properties.put("input-templates", "val:{outer_{inner}}");

    when(messageContext.getVariable("inner")).thenReturn("key");
    when(messageContext.getVariable("outer_key")).thenReturn("resolved-value");

    CelEvaluator evaluator = new CelEvaluator(properties);
    ExecutionResult result = evaluator.execute(messageContext, executionContext);

    assertEquals(ExecutionResult.SUCCESS, result);
    verify(messageContext).setVariable("cel_result", true);
  }

  @Test
  public void testTemplateResolution() {
    Map<String, String> properties = new HashMap<>();
    properties.put("expression", "full_url == 'https://example.com/api/v1'");
    properties.put("input-templates", "full_url:https://{host}/api/{version}");

    when(messageContext.getVariable("host")).thenReturn("example.com");
    when(messageContext.getVariable("version")).thenReturn("v1");

    CelEvaluator evaluator = new CelEvaluator(properties);
    ExecutionResult result = evaluator.execute(messageContext, executionContext);

    assertEquals(ExecutionResult.SUCCESS, result);
    verify(messageContext).setVariable("cel_result", true);
  }

  @Test
  public void testInputTemplatesWithEscapedCommasAndBackslashes() {
    Map<String, String> properties = new HashMap<>();
    properties.put(
        "expression",
        "greeting == 'Hello, Alice' && dir == 'C:\\\\' && suffix == 'v1'");
    properties.put(
        "input-templates", "greeting:Hello\\, {user_name}, dir:C:\\\\, suffix:v1");

    when(messageContext.getVariable("user_name")).thenReturn("Alice");

    CelEvaluator evaluator = new CelEvaluator(properties);
    ExecutionResult result = evaluator.execute(messageContext, executionContext);

    assertEquals(ExecutionResult.SUCCESS, result);
    verify(messageContext).setVariable("cel_result", true);
  }

  @Test
  public void testStaticMapLiteralExpressions() {
    Map<String, String> membershipProps = new HashMap<>();
    membershipProps.put("expression", "role in {'admin': true, 'editor': true}");
    membershipProps.put("input-variables", "role");
    when(messageContext.getVariable("role")).thenReturn("admin");

    CelEvaluator membershipEval = new CelEvaluator(membershipProps);
    assertEquals(ExecutionResult.SUCCESS, membershipEval.execute(messageContext, executionContext));
    verify(messageContext).setVariable("cel_result", true);

    Map<String, String> topLevelMapProps = new HashMap<>();
    topLevelMapProps.put("expression", "{'ok': true}");
    topLevelMapProps.put("output-variable", "map_result");

    CelEvaluator mapEval = new CelEvaluator(topLevelMapProps);
    assertEquals(ExecutionResult.SUCCESS, mapEval.execute(messageContext, executionContext));
    Map<String, Object> expectedMap = new HashMap<>();
    expectedMap.put("ok", true);
    verify(messageContext).setVariable("map_result", expectedMap);
  }

  @Test
  public void testStaticExpressionWithBraceStringLiteral() {
    Map<String, String> properties = new HashMap<>();
    properties.put("expression", "body.startsWith('{')");
    properties.put("input-variables", "body");

    when(messageContext.getVariable("body")).thenReturn("{\"a\":1}");

    CelEvaluator evaluator = new CelEvaluator(properties);
    ExecutionResult result = evaluator.execute(messageContext, executionContext);

    assertEquals(ExecutionResult.SUCCESS, result);
    verify(messageContext).setVariable("cel_result", true);
  }
}
