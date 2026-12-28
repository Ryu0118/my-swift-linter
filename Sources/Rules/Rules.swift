import SwiftASTLint
import SwiftSyntax

/// The rule set applied across the entire project.
public let rules = RuleSet {
    deepNestingRule
    collapsibleIfRule
    hoistRepeatedInstanceRule
    singleLargeTypePerFileRule
    propertyDeclarationOrderingRule
    functionAccessModifierGroupingRule
    swiftUIViewPropertyRule
    branchAssignmentToTupleRule
    noTopLevelFunctionRule
    returnIfExpressionRule
    returnSwitchExpressionRule
    useURLFilePathRule
    meaningfulSuiteDescriptionRule
    testFunctionNamingRule
    testDescriptionDuplicatesNameRule
    testDisplayNameLiteralRule
    missingDocsRule
}
