import SwiftUI
import AVKit
import UniformTypeIdentifiers

private let accent = Color(red: 0.98, green: 0.33, blue: 0.26)
private let panel = Color(red: 0.11, green: 0.13, blue: 0.16)
private let canvas = Color(red: 0.045, green: 0.055, blue: 0.07)

struct RootView: View {
    @StateObject private var queue = YouTubeQueue()
    @ObservedObject private var native = NativeVideoStore.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab = 0
    @State private var addYouTube = false
    @State private var addNative = false
    @State private var importing = false
    @State private var link = ""
    @State private var title = ""
    @State private var confirmedRights = false

    var body: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 13).fill(accent).frame(width: 43, height: 43)
                    Image(systemName: "play.fill").font(.system(size: 19, weight: .bold)).foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("DriveTube").font(.system(size: 24, weight: .bold, design: .rounded))
                    Text("Personal video queue").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { tab = 2 } label: {
                    Image(systemName: "car.side").font(.system(size: 22)).frame(width: 45, height: 45).background(panel, in: RoundedRectangle(cornerRadius: 13))
                }.accessibilityLabel("CarPlay compatibility")
            }.padding(.horizontal, 20)
            Picker("Library", selection: $tab) {
                Text("YouTube").tag(0); Text("My Videos").tag(1); Text("CarPlay").tag(2)
            }.pickerStyle(.segmented).padding(.horizontal, 20)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if tab == 0 { youtubeTab }
                    else if tab == 1 { nativeTab }
                    else { compatibilityTab }
                }.padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 30)
            }.scrollIndicators(.hidden)
        }
        .padding(.top, 10)
        .background(canvas.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .tint(accent)
        .onChange(of: tab) { _, newTab in if newTab == 0 { native.stop() } }
        .sheet(isPresented: $addYouTube) { addSheet(isYouTube: true) }
        .sheet(isPresented: $addNative) { addSheet(isYouTube: false) }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.movie], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls): if let url = urls.first { native.importMovie(url) }
            case .failure(let error): native.message = error.localizedDescription
            }
        }
    }
    private var youtubeTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let current = queue.current {
                GeometryReader { geo in
                    if scenePhase == .active {
                        OfficialYouTubePlayer(videoID: current.id)
                            .id(current.id)
                    } else {
                        Color.black.overlay(Text("Player paused off screen").font(.caption).foregroundStyle(.secondary))
                    }
                }.frame(minHeight: 200).aspectRatio(16/9, contentMode: .fit).clipped().clipShape(RoundedRectangle(cornerRadius: 16))
                VStack(alignment: .leading, spacing: 5) {
                    Text(current.title).font(.title2.weight(.semibold))
                    Text("Video \((queue.position ?? 0) + 1) of \(queue.entries.count) · YouTube").font(.subheadline).foregroundStyle(.secondary)
                }
                transport(previous: queue.previous, next: queue.next, canPrevious: queue.canPrevious, canNext: queue.canNext)
                Link(destination: current.watchURL) {
                    Label("Open in YouTube", systemImage: "arrow.up.right.square").font(.subheadline.weight(.medium))
                }
                Text("Use the official player's play, pause and fullscreen controls. Some videos cannot be embedded.").font(.caption).foregroundStyle(.secondary)
            } else {
                emptyCard(icon: "play.rectangle", headline: "Your videos, in order", detail: "Add YouTube links to build a personal playlist. Use Previous and Next to change videos.")
            }
            sectionHeader("Video queue", count: queue.entries.count) {
                resetInput(); queue.message = ""; addYouTube = true
            }
            ForEach(queue.entries) { entry in
                queueRow(title: entry.title, subtitle: "YouTube · \(entry.id)", active: entry.id == queue.selectedID, select: { queue.select(entry.id) }, remove: { queue.remove(entry.id) })
            }
            if queue.entries.isEmpty {
                Button { resetInput(); addYouTube = true } label: {
                    Label("Add first video", systemImage: "plus").fontWeight(.semibold).frame(maxWidth: .infinity).padding(16).background(accent, in: RoundedRectangle(cornerRadius: 14)).foregroundStyle(.white)
                }.buttonStyle(.plain)
            }
        }
    }
    private var nativeTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            if let current = native.current {
                VideoPlayer(player: native.player)
                    .aspectRatio(16/9, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 16))
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(current.title).font(.title2.weight(.semibold))
                        Text("Video \((native.position ?? 0) + 1) of \(native.entries.count)").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    RoutePicker().frame(width: 45, height: 45)
                }
                HStack(spacing: 10) {
                    transportButton("Previous", symbol: "backward.end.fill", enabled: native.canPrevious, action: native.previous)
                    Button(action: native.toggle) {
                        Image(systemName: native.playing ? "pause.fill" : "play.fill").font(.title2.weight(.semibold)).frame(width: 64, height: 59).background(accent, in: RoundedRectangle(cornerRadius: 16)).foregroundStyle(.white)
                    }.buttonStyle(.plain).accessibilityLabel(native.playing ? "Pause" : "Play")
                    transportButton("Next", symbol: "forward.end.fill", enabled: native.canNext, action: native.next)
                }
            } else {
                emptyCard(icon: "film.stack", headline: "Play your own videos", detail: "Import a video you own or add a permitted direct video URL. Use the AirPlay button to test compatible displays while parked.")
            }
            HStack(spacing: 10) {
                Button { importing = true } label: { Label("Import video", systemImage: "folder").frame(maxWidth: .infinity).padding(14).background(panel, in: RoundedRectangle(cornerRadius: 12)) }
                Button { resetInput(); native.message = ""; addNative = true } label: { Label("Add URL", systemImage: "link").frame(maxWidth: .infinity).padding(14).background(panel, in: RoundedRectangle(cornerRadius: 12)) }
            }.buttonStyle(.plain).font(.subheadline.weight(.semibold))
            if !native.message.isEmpty { Text(native.message).foregroundStyle(.orange).font(.caption) }
            Text("My queue").font(.title3.weight(.bold))
            ForEach(native.entries) { item in
                queueRow(title: item.title, subtitle: item.local ? "Imported video" : "Direct video", active: native.currentID == item.id, select: { native.select(item) }, remove: { native.remove(item) })
            }
        }
    }
    private var compatibilityTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            emptyCard(icon: "car.side", headline: "CarPlay compatibility", detail: "Test the original wired infotainment system while safely parked. An iOS app cannot add video capability to unsupported hardware.")
            VStack(alignment: .leading, spacing: 12) {
                infoRow("Vehicle", value: "Maruti Suzuki S-Cross (2019 assumed)")
                Divider()
                infoRow("Connection", value: "Wired CarPlay / USB")
                Divider()
                infoRow("YouTube", value: "Official iPhone player only")
                Divider()
                infoRow("Test status", value: native.carPlayStatus)
            }.padding(16).background(panel, in: RoundedRectangle(cornerRadius: 16))
            Text("Parked video test").font(.title3.weight(.bold))
            VStack(alignment: .leading, spacing: 12) {
                step("1", "Connect wired CarPlay while parked.")
                step("2", "Import a personal video in My Videos and select it.")
                step("3", "Tap AirPlay in the video screen. Choose your car only if it appears as a video route.")
                step("4", "Try Previous and Next on your phone. On supported setups, steering-wheel controls may operate native videos.")
            }.padding(16).background(panel, in: RoundedRectangle(cornerRadius: 16))
            Text("Native CarPlay template testing requires approval from Apple and appropriate signing. Native video support is not guaranteed on this car. Never watch video while driving.").font(.footnote).foregroundStyle(.secondary)
        }
    }
    private func infoRow(_ label: String, value: String) -> some View {
        HStack(alignment: .top) {
            Text(label).font(.subheadline).foregroundStyle(.secondary)
            Spacer()
            Text(value).font(.subheadline.weight(.medium)).multilineTextAlignment(.trailing)
        }
    }
    private func step(_ number: String, _ label: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(number).font(.caption.bold()).frame(width: 24, height: 24).background(accent.opacity(0.16), in: Circle())
            Text(label).font(.subheadline).fixedSize(horizontal: false, vertical: true)
        }
    }
    private func transport(previous: @escaping () -> Void, next: @escaping () -> Void, canPrevious: Bool, canNext: Bool) -> some View {
        HStack(spacing: 12) {
            transportButton("Previous", symbol: "backward.end.fill", enabled: canPrevious, action: previous)
            transportButton("Next", symbol: "forward.end.fill", enabled: canNext, action: next)
        }
    }
    private func transportButton(_ label: String, symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(label, systemImage: symbol).font(.subheadline.weight(.semibold)).lineLimit(1)
                .frame(maxWidth: .infinity).frame(height: 59).background(panel, in: RoundedRectangle(cornerRadius: 14))
                .foregroundStyle(enabled ? Color.white : Color.gray)
        }.buttonStyle(.plain).disabled(!enabled)
    }
    private func queueRow(title: String, subtitle: String, active: Bool, select: @escaping () -> Void, remove: @escaping () -> Void) -> some View {
        HStack(spacing: 11) {
            Button(action: select) {
                HStack(spacing: 12) {
                    Image(systemName: active ? "play.circle.fill" : "play.rectangle")
                        .font(.system(size: 27)).foregroundStyle(active ? accent : Color.gray).frame(width: 38)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(title).font(.subheadline.weight(.semibold)).lineLimit(2)
                        Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            Button(role: .destructive, action: remove) {
                Image(systemName: "trash").font(.subheadline).foregroundStyle(.secondary).frame(width: 40, height: 40)
            }.buttonStyle(.plain).accessibilityLabel("Remove \(title)")
        }.padding(10).background(panel, in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(active ? accent.opacity(0.65) : Color.clear, lineWidth: 1))
    }
    private func sectionHeader(_ title: String, count: Int, add: @escaping () -> Void) -> some View {
        HStack {
            Text(title).font(.title3.weight(.bold))
            Text("\(count)").font(.caption).foregroundStyle(.secondary)
            Spacer()
            Button(action: add) { Label("Add", systemImage: "plus").font(.subheadline.weight(.semibold)) }
        }
    }
    private func emptyCard(icon: String, headline: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon).font(.system(size: 28)).foregroundStyle(accent)
            Text(headline).font(.title2.weight(.bold))
            Text(detail).font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(20).background(panel, in: RoundedRectangle(cornerRadius: 17))
    }
    private func resetInput() { link = ""; title = ""; confirmedRights = false }
    private func addSheet(isYouTube: Bool) -> some View {
        NavigationStack {
            Form {
                Section(isYouTube ? "YouTube video" : "Authorized direct video") {
                    TextField(isYouTube ? "YouTube link or video ID" : "HTTPS video URL", text: $link).textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                    TextField("Display name (optional)", text: $title)
                    if !isYouTube { Toggle("I have permission to play this video", isOn: $confirmedRights) }
                }
                if !(isYouTube ? queue.message : native.message).isEmpty {
                    Text(isYouTube ? queue.message : native.message).foregroundStyle(.orange)
                }
                Section {
                    Button("Add to queue") {
                        if isYouTube {
                            if queue.add(link, title: title) { addYouTube = false }
                        } else if confirmedRights && native.addURL(link, title: title) { addNative = false }
                    }.disabled(link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || (!isYouTube && !confirmedRights))
                }
            }.navigationTitle("Add video").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { addYouTube = false; addNative = false } } }
        }.preferredColorScheme(.dark).tint(accent)
    }
}

struct RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.prioritizesVideoDevices = true
        picker.tintColor = .white
        picker.activeTintColor = UIColor(red: 0.98, green: 0.33, blue: 0.26, alpha: 1)
        picker.accessibilityLabel = "Choose AirPlay video route"
        return picker
    }
    func updateUIView(_ view: AVRoutePickerView, context: Context) {}
}
