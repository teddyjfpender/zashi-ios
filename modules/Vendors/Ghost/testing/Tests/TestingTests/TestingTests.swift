import XCTest
@testable import GhostTesting

final class TestingTests: XCTestCase {
  func testBasicSanityTest() {
    XCTAssertTrue(true)
  }

  func testDevnetConfigDefaults() {
    let config = DevnetConfig.default
    XCTAssertEqual(config.port, 5050)
    XCTAssertEqual(config.rpcURL.absoluteString, "http://127.0.0.1:5050/rpc")
  }

  func testDevnetConfigCustomPort() {
    let config = DevnetConfig(port: 8080)
    XCTAssertEqual(config.port, 8080)
    XCTAssertEqual(config.rpcURL.absoluteString, "http://127.0.0.1:8080/rpc")
  }

  func testDevnetPredeployedAccount() {
    let account = DevnetAccount.predeployed
    XCTAssertFalse(account.address.isEmpty)
    XCTAssertFalse(account.privateKey.isEmpty)
  }
}
