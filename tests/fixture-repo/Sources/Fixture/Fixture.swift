import CFixture

/// The answer the prebuilt C fixture library returns, proving the archive linked.
public func fixtureAnswer() -> Int { Int(fixture_answer()) }
