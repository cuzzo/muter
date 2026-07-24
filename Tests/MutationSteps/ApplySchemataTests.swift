@testable import muterCore
import SwiftParser
import SwiftSyntax
import XCTest

final class ApplySchemataTests: MuterTestCase {
    private let state = MutationTestState()
    private let sut = ApplySchemata()

    override func setUp() {
        super.setUp()
    }

    // MARK: - Lazy Loading Tests

    func test_appliesSchemataWithCachedSourceCode() async throws {
        // Setup: Create a mutation mapping with cached source
        let testFilePath = "\(fixturesDirectory)/sampleForDiscoveringMutations.swift"
        let sourceCode = Parser.parse(source: """
            func example() -> Bool {
                return true
            }
            """)

        state.sourceCodeByFilePath[testFilePath] = sourceCode

        // Create a simple mutation mapping
        let mapping = SchemataMutationMapping(filePath: testFilePath)

        state.mutationMapping = [mapping]

        // The sut should use cached source code
        let result = try await sut.run(with: state)
        XCTAssertEqual(result.count, 0) // ApplySchemata returns empty changes
    }

    func test_appliesSchemataWithLazyLoadedSourceCode() async throws {
        let source = "return true"
        let testFilePath = "\(fixturesDirectory)/lazy-loaded-source.swift"
        let discoveredSource = Parser.parse(source: source)
        let mapping = SchemataMutationMapping(filePath: testFilePath)
        let schema = try MutationSchema.make(
            filePath: testFilePath,
            syntaxMutation: "return false"
        )
        mapping.add(discoveredSource.statements, schema)

        try source.write(toFile: testFilePath, atomically: true, encoding: .utf8)
        defer { try? FileManager.default.removeItem(atPath: testFilePath) }

        state.sourceCodeByFilePath = [:]
        state.mutationMapping = [mapping]

        let expected = MuterRewriter(mapping).visit(discoveredSource).description
        _ = try await sut.run(with: state)

        XCTAssertNotEqual(writeFile.contentPassed, source)
        XCTAssertEqual(writeFile.contentPassed, expected)
        XCTAssertEqual(writeFile.pathPassed, testFilePath)
    }

    func test_skipsFilesWithMissingSource() async throws {
        // Setup: Create a mutation mapping for a non-existent file
        let testFilePath = "/nonexistent/path/to/file.swift"

        state.sourceCodeByFilePath = [:]

        let mapping = SchemataMutationMapping(filePath: testFilePath)
        state.mutationMapping = [mapping]

        // Should skip missing files without crashing
        let result = try await sut.run(with: state)
        XCTAssertEqual(result.count, 0)
    }

    func test_handlesEmptyMutationMapping() async throws {
        state.mutationMapping = []
        state.sourceCodeByFilePath = [:]

        let result = try await sut.run(with: state)
        XCTAssertEqual(result.count, 0)
    }

    func test_handlesMultipleMutationMappings() async throws {
        // Setup multiple mappings - some with cached source, some without
        let testFilePath1 = "\(fixturesDirectory)/sampleForDiscoveringMutations.swift"
        let testFilePath2 = "\(fixturesDirectory)/sample With Spaces For Discovering Mutations.swift"

        // Only cache one file
        let sourceCode = Parser.parse(source: "func test() {}")
        state.sourceCodeByFilePath[testFilePath1] = sourceCode

        let mapping1 = SchemataMutationMapping(filePath: testFilePath1)
        let mapping2 = SchemataMutationMapping(filePath: testFilePath2)
        state.mutationMapping = [mapping1, mapping2]

        // Should handle both cached and uncached files
        let result = try await sut.run(with: state)
        XCTAssertEqual(result.count, 0)
    }
}
