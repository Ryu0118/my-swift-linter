@testable import Rules
import SwiftASTLint
import SwiftASTLintTestSupport
import Testing

@Suite("test-display-name-literal: rejects constructed Swift Testing display names")
struct TestDisplayNameLiteralRuleTests {
    private let rule: any RuleProtocol

    init() throws {
        rule = try #require(rules.find(id: "test-display-name-literal"))
    }

    @Test("A constructed display name produces one error for each test or suite attribute", arguments: [
        #"@Test("first " + "second") func check() {}"#,
        #"@Test(("first " + "second")) func check() {}"#,
        ##"@Test(("item \(value)")) func check() {}"##,
        #"@Test(prefix + " suffix") func check() {}"#,
        #"@Test("first " + value + " third", arguments: [1]) func check(_ x: Int) {}"#,
        ##"@Test("item \(value)") func check() {}"##,
        ##"@Test(#"item \#(value)"#) func check() {}"##,
        #"@Suite("first " + "second") struct Checks {}"#,
        ##"@Suite("item \(value)") struct Checks {}"##,
        #"@Testing.Test("first " + "second") func check() {}"#,
        ##"@Testing.Suite("item \(value)") struct Checks {}"##,
    ])
    func rejectsConstructedNames(source: String) throws {
        let diagnostics = rule.lint(source: source)
        #expect(diagnostics.count == 1)
        let diagnostic = try #require(diagnostics.first)
        #expect(diagnostic.severity == .error)
        #expect(diagnostic.message.lowercased().contains("literal"))
        #expect(diagnostic.message.lowercased().contains("name"))
        #expect(!diagnostic.isFixable)
    }

    @Test("Literal display names and attributes without an identifiable constructed display name are allowed", arguments: [
        #"@Test("Plain display name") func check() {}"#,
        ##"@Test(#"literal \(notInterpolation)"#) func check() {}"##,
        ##"@Test("literal \\(notInterpolation)") func check() {}"##,
        ##"@Test(#"raw quotation: "text""#) func check() {}"##,
        #"@Suite("plain suite name") struct Checks {}"#,
        #"@Testing.Test("literal") func check() {}"#,
        "@Test func check() {}",
        "@Test() func check() {}",
        "@Suite struct Checks {}",
        "@Suite() struct Checks {}",
        "@Test(.disabled()) func check() {}",
        #"@Test(.disabled("first " + "second")) func check() {}"#,
        ##"@Test(.disabled("reason \(value)")) func check() {}"##,
        #"@Test(arguments: ["first " + "second"]) func check(_ name: String) {}"#,
        ##"@Test("literal", .disabled("reason \(value)")) func check() {}"##,
        #"@Test(.serialized, "first " + "second") func check() {}"#,
        #"@Test(name: "first " + "second") func check() {}"#,
        #"@Other.Test("first " + "second") func check() {}"#,
        #"@Testing.Other("first " + "second") func check() {}"#,
        ##"@Other.Suite("item \(value)") struct Checks {}"##,
        #"@Custom("first " + "second") func check() {}"#,
        "/* @Test(\"a\" + \"b\") */\nfunc check() {}",
        ##"let source = #"@Test("a" + "b") func check() {}"#"##,
        "",
    ])
    func ignoresOtherContexts(source: String) {
        #expect(rule.lint(source: source).isEmpty)
    }

    @Test("Multiline and raw multiline literals are valid when they contain no interpolation")
    func allowsLiteralMultilineNames() {
        let source = ##"""
        @Test("""
            a complete
            display name
            """)
        func first() {}

        @Suite(#"""
            literal \(notInterpolation)
            """#)
        struct Checks {}
        """##
        #expect(rule.lint(source: source).isEmpty)
    }

    @Test("Interpolation inside an actual multiline literal is diagnosed")
    func rejectsInterpolatedMultilineName() throws {
        let source = ##"""
        @Test("""
            item \(value)
            with context
            """)
        func check() {}
        """##
        let diagnostics = rule.lint(source: source)
        #expect(diagnostics.count == 1)
        let diagnostic = try #require(diagnostics.first)
        #expect(diagnostic.severity == .error)
    }

    @Test("Multiple constructed attributes including nested suites are reported independently")
    func countsAcrossNestedAndSeparateDeclarations() {
        let source = ##"""
        import Testing

        @Suite("outer " + "suite")
        struct Outer {
            @Test("literal name")
            func first() {}

            @Test("check \(value)", arguments: [1, 2])
            func second(_ value: Int) {}

            @Suite("nested " + "suite")
            struct Inner {
                @Test(.disabled("first " + "second"))
                func skipped() {}
            }
        }

        @Test("another " + "name")
        func outside() {}
        """##
        #expect(rule.lint(source: source).count == 4)
    }

    @Test("YAML severity override changes the diagnostic severity, not which names are rejected")
    func severityOverride() throws {
        let source = #"@Test("first " + "second") func check() {}"#
        let diagnostics = rule.lint(source: source, argsYAML: "severity: warning\n")
        #expect(diagnostics.count == 1)
        let diagnostic = try #require(diagnostics.first)
        #expect(diagnostic.severity == .warning)
        #expect(rule.lint(source: #"@Test("literal") func check() {}"#).isEmpty)
    }

    @Test("Autofix must not rewrite the meaning of a computed display name")
    func leavesSourceUntouched() throws {
        let source = ##"@Test("item \(value)") func check() {}"##
        let (diagnostics, fixedSource) = rule.lintAndFix(source: source)
        #expect(diagnostics.count == 1)
        let diagnostic = try #require(diagnostics.first)
        #expect(!diagnostic.isFixable)
        #expect(fixedSource == nil)
    }
}
