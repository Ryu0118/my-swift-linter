import SwiftASTLint
import SwiftSyntax

struct TestDisplayNameLiteralArgs: Codable, Sendable {
    var severity: Severity = .error
}

/// Detects known compile-time failures in Swift Testing's first unlabeled display-name argument.
///
/// Only concatenation with a string-literal operand and actual string interpolation are checked.
/// Trait expressions and parameterized arguments can contain strings, so the rule does not look
/// inside them or attempt to infer the type of arbitrary expressions.
let testDisplayNameLiteralRule = ParameterizedRule(
    id: "test-display-name-literal",
    description: "Detects string concatenation and interpolation in Swift Testing display names.",
    defaultArguments: TestDisplayNameLiteralArgs(),
) { file, context, args in
    TestDisplayNameLiteralVisitor(context: context, severity: args.severity).walk(file)
}

private final class TestDisplayNameLiteralVisitor: SyntaxVisitor {
    let context: LintContext
    let severity: Severity

    init(context: LintContext, severity: Severity) {
        self.context = context
        self.severity = severity
        super.init(viewMode: .sourceAccurate)
    }

    override func visit(_ node: AttributeSyntax) -> SyntaxVisitorContinueKind {
        guard let name = testingMacroName(node.attributeName),
              case let .argumentList(arguments) = node.arguments,
              let first = arguments.first,
              first.label == nil,
              isConstructedDisplayName(first.expression)
        else { return .visitChildren }

        context.report(
            on: first.expression,
            message: "Use a single non-interpolated string literal for @\(name)'s display name. "
                + "Move extra detail to a comment instead of constructing the name.",
            severity: severity,
        )
        return .skipChildren
    }

    private func testingMacroName(_ type: TypeSyntax) -> String? {
        let name: String
        if let simple = type.as(IdentifierTypeSyntax.self), simple.genericArgumentClause == nil {
            name = simple.name.text
        } else if let member = type.as(MemberTypeSyntax.self),
                  let module = member.baseType.as(IdentifierTypeSyntax.self),
                  module.name.text == "Testing",
                  module.genericArgumentClause == nil,
                  member.genericArgumentClause == nil
        {
            name = member.name.text
        } else {
            return nil
        }
        return name == "Test" || name == "Suite" ? name : nil
    }

    private func isConstructedDisplayName(_ expression: ExprSyntax) -> Bool {
        let value = unwrapped(expression)
        if let string = value.as(StringLiteralExprSyntax.self) {
            return string.segments.contains { $0.is(ExpressionSegmentSyntax.self) }
        }
        guard let sequence = value.as(SequenceExprSyntax.self) else { return false }
        let elements = Array(sequence.elements)
        guard elements.count >= 3, !elements.count.isMultiple(of: 2) else { return false }

        // SwiftParser leaves operators in a sequence. Only inspect additive chains, not
        // other binary expressions that happen to contain both a plus and a string.
        let operators = elements.enumerated().filter { !$0.offset.isMultiple(of: 2) }
        guard operators.allSatisfy({ $0.element.as(BinaryOperatorExprSyntax.self)?.operator.text == "+" }) else {
            return false
        }
        return elements.enumerated().contains { index, operand in
            index.isMultiple(of: 2)
                && (unwrapped(operand).is(StringLiteralExprSyntax.self) || isConstructedDisplayName(operand))
        }
    }

    private func unwrapped(_ expression: ExprSyntax) -> ExprSyntax {
        var value = expression
        // A single parenthesized expression is still the same display-name argument;
        // tuples or arguments of function calls are not.
        while let tuple = value.as(TupleExprSyntax.self),
              tuple.elements.count == 1,
              let first = tuple.elements.first,
              first.label == nil,
              first.trailingComma == nil
        {
            value = first.expression
        }
        return value
    }
}
