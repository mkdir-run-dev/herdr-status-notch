import XCTest

final class HerdrAppClientTests: XCTestCase {
    private typealias Client = HerdrAppClient

    private func window(_ children: String, machine: String = "") throws -> Client.WindowList {
        let json = """
        {"spaces":[
            {"id":"sp1","name":"first","machine":"\(machine)","tabs":[
                {"id":"tab1","terminals":[
                    {"terminal":"t1","status":"idle","sub_agents":\(children)}
                ]}
            ]},
            {"id":"sp2","name":"second","tabs":[
                {"id":"tab2","terminals":[{"terminal":"t2","status":"working"}]}
            ]}
        ]}
        """
        return try JSONDecoder().decode(Client.WindowList.self, from: Data(json.utf8))
    }

    private func core(status: String, state: String = "live") -> [String: Client.CoreTerminal] {
        ["t3": Client.CoreTerminal(
            address: "t3", agent: "codex", cwd: "/project", state: state,
            status: status, whereLabel: nil
        )]
    }

    func testAddressInOneSpacePreservesIDsAndFocusInBothSpaces() throws {
        let list = try window(#"["t3"]"#)
        let records = core(status: "blocked")
        let snapshot = Client.build(window: list, core: records) { _ in nil }

        XCTAssertEqual(snapshot.workspaces.map(\.id), ["sp1", "sp2"])
        XCTAssertEqual(snapshot.tabs.map(\.id), ["tab1", "tab2"])
        XCTAssertEqual(snapshot.tabs.map(\.status), [.blocked, .working])
        let child = try XCTUnwrap(snapshot.agents.first { $0.terminalID == "t3" })
        XCTAssertEqual(child.workspaceId, "sp1")
        XCTAssertEqual(child.tabId, "tab1")
        XCTAssertEqual(child.agent, "codex")
        XCTAssertEqual(Client.leadTerminal(in: list.spaces[0].tabs ?? [], core: records), "t3")
        XCTAssertEqual(Client.leadTerminal(in: list.spaces[1].tabs ?? [], core: records), "t2")
    }

    func testUnknownAndMissingChildrenDoNotHideNestedAgents() throws {
        let list = try window("""
        [null, {}, 42, "missing", {"terminal":"t4","status":"working","sub_agents":[
            {"terminal":"t5","status":"blocked"}
        ]}]
        """)
        let snapshot = Client.build(window: list, core: [:]) { _ in nil }

        XCTAssertEqual(snapshot.agents.compactMap(\.terminalID), ["t1", "t4", "t5", "t2"])
        XCTAssertEqual(Client.leadTerminal(in: list.spaces[0].tabs ?? []), "t5")
    }

    func testSeenCompletionDoesNotReappearOrStealFocus() throws {
        let list = try window(#"["t3"]"#)
        let records = core(status: "done")
        let tabs = list.spaces[0].tabs ?? []
        let snapshot = Client.build(window: list, core: records, seenDone: ["t3"]) { _ in nil }

        XCTAssertEqual(snapshot.tabs.first?.status, .idle)
        XCTAssertEqual(Client.leadTerminal(in: tabs, core: records), "t3")
        XCTAssertNil(Client.leadTerminal(in: tabs, core: records, seenDone: ["t3"]))
    }

    func testFinishedAndUnavailableChildrenLeaveParentIntact() throws {
        let list = try window(#"["t3"]"#)
        for records in [core(status: "blocked", state: "finished"), [:]] {
            let snapshot = Client.build(window: list, core: records) { _ in nil }
            XCTAssertEqual(snapshot.agents.compactMap(\.terminalID), ["t1", "t2"])
            XCTAssertNil(Client.leadTerminal(in: list.spaces[0].tabs ?? [], core: records))
        }
    }

    func testRemoteAddressDoesNotPickUpLocalAgent() throws {
        let list = try window(#"["t3"]"#, machine: "remote")
        let snapshot = Client.build(window: list, core: core(status: "blocked")) { _ in nil }

        XCTAssertEqual(snapshot.agents.compactMap(\.terminalID), ["t1", "t2"])
        XCTAssertEqual(snapshot.tabs.first?.status, .idle)
    }
}
