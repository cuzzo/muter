import SwiftSyntax

final class MuterRewriter: SyntaxRewriter {
    private let schemataMappings: SchemataMutationMapping

    required init(_ schemataMappings: SchemataMutationMapping) {
        self.schemataMappings = schemataMappings
    }

    override func visit(_ node: CodeBlockItemListSyntax) -> CodeBlockItemListSyntax {
        let rewrittenNode = super.visit(node)

        guard let mutationSchemata = schemataMappings.schemata(node) else {
            return rewrittenNode
        }

        return MutationSwitch.apply(
            mutationSchemata: mutationSchemata,
            with: rewrittenNode
        )
    }
}
