// mkdir -p build && swiftc Sources/Protocol.swift Tests/ProtocolTests.swift -o build/protocol-tests && build/protocol-tests
@main
enum ProtocolTests {
    // apply() receives frames after PacketParser has already checked their CRCs.
    static func packet(_ data: [UInt8]) -> [UInt8] {
        [UInt8](repeating: 0, count: 9) + [0x5b, 0x03] + data + [0, 0]
    }

    static func identity(mic: String) -> [UInt8] {
        let receiver = Array("DJI Mic Mini 2".utf8)
        var data = [UInt8](repeating: 0, count: 45)
        data[3] = 0x01
        data[44] = UInt8(receiver.count)
        data += receiver
        var tx = [UInt8](repeating: 0, count: 42)
        tx[0] = 1
        tx[1] = 1
        tx[41] = UInt8(mic.utf8.count)
        return packet(data + tx + mic.utf8)
    }

    static func main() {
        var state = MicState(link: .connected)
        let levels = packet([0, 0, 0, 5, 1, 0, 0, 0, 0, 42])
        precondition(apply(packet: levels, to: &state, includeLevels: false).isEmpty)
        precondition(state.tx.isEmpty)

        var status = [UInt8](repeating: 0, count: 41 + 32)
        status[3] = 0x03
        status[41] = 2
        status[42] = 1
        status[48] = 4 << 2
        status[50] = 0x40
        apply(packet: packet(status), to: &state, includeLevels: false)
        precondition(state.tx[1]?.batteryLevel == 4 && state.tx[1]?.voiceToneRich == nil)
        precondition(state.tx[1]?.miniModel == nil)
        precondition(TxInfo(slot: 1, name: "DJI Mic Mini 2S").miniModel == nil)
        apply(packet: identity(mic: "DJI Mic Mini"), to: &state, includeLevels: false)
        precondition(state.displayName == "DJI Mic Mini" && state.rx?.name == "DJI Mic Mini 2")
        precondition(state.tx[1]?.miniModel == .mini)
        precondition(apply(packet: levels, to: &state) == [1: 42])

        apply(packet: identity(mic: "DJI Mic Mini 2"), to: &state)
        apply(packet: packet(status), to: &state)
        precondition(state.displayName == "DJI Mic Mini 2" && state.tx[1]?.voiceToneRich == true)
        precondition(state.tx[1]?.miniModel == .mini2)
        apply(packet: identity(mic: "DJI Mic Mini"), to: &state)
        precondition(state.tx[1]?.voiceToneRich == nil)
        state.tx[2] = TxInfo(slot: 2, name: "DJI Mic Mini")
        precondition(state.displayName == "DJI Mic Mini")
        state.tx[2]?.name = "DJI Mic Mini 2"
        precondition(state.displayName == "DJI Mic Mini + DJI Mic Mini 2")
        precondition(state.transmitters.map(\.miniModel) == [.mini, .mini2])
        state.tx[1]?.name = "DJI Mic Mini 2"
        state.tx[2]?.name = "DJI Mic Mini"
        precondition(state.transmitters.map(\.miniModel) == [.mini2, .mini])
        state.tx.removeAll()
        precondition(state.displayName == "Receiver · DJI Mic Mini 2")
    }
}
