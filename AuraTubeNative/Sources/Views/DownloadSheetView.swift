import SwiftUI
import AppKit

@MainActor
final class DownloadSheetViewModel: ObservableObject {
    @Published var selectedTier = "1080"
    @Published var isAudioOnly = false
    @Published var isStarted = false
    @Published var currentDownloadId: String? = nil
}

/// One option in a row of choices: the selected one is outlined in ink, so the solid fill stays
/// reserved for the main action.
struct ChoiceButtonStyle: ButtonStyle {
    var isSelected: Bool
    var height: CGFloat
    @Environment(\.colorScheme) private var colorScheme
    
    func makeBody(configuration: Configuration) -> some View {
        let ink = ThemeColor.textPrimary(for: colorScheme)
        let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        configuration.label
            .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
            .foregroundColor(ink.opacity(isSelected ? 1 : 0.7))
            .lineLimit(1)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(shape.fill(ink.opacity(0.05)))
            .overlay(shape.strokeBorder(ink.opacity(isSelected ? 0.9 : 0), lineWidth: 1.25))
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

public struct DownloadSheetView: View {
    let video: Video
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var vm = DownloadSheetViewModel()
    @ObservedObject private var downloadManager = DownloadManager.shared
    
    private var isDark: Bool {
        colorScheme == .dark
    }
    
    private var currentItem: DownloadItem? {
        if let id = vm.currentDownloadId {
            return downloadManager.downloads.first(where: { $0.id == id })
        }
        return nil
    }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            headerView
            videoCardPreview
            if !vm.isStarted {
                configView
            } else {
                progressView
            }
            footerView
        }
        .padding(22)
        .frame(width: 460)
        .sheetSurface()
    }
    
    // MARK: - Header
    @ViewBuilder
    private var headerView: some View {
        HStack {
            HStack(spacing: 8) {
                Text(vm.isStarted ? "Tiến trình tải về" : "Tải phương tiện")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(ThemeColor.textPrimary(for: colorScheme))
            }
            Spacer()
            Button(action: { dismiss() }) {
                Image(systemName: "xmark")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                    .frame(width: 24, height: 24)
                    .background(
                        Circle()
                            .fill(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
                    )
                    .overlay(
                        Circle()
                            .stroke(isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.08), lineWidth: 0.75)
                    )
            }
            .buttonStyle(.plain)
        }
    }
    
    // MARK: - Video Card Preview (Recessed Frosted Plate)
    @ViewBuilder
    private var videoCardPreview: some View {
        HStack(spacing: 12) {
            AsyncImage(url: URL(string: video.thumbnail)) { phase in
                if let img = phase.image {
                    img.resizable().scaledToFill()
                } else {
                    Color.gray.opacity(0.2)
                }
            }
            .frame(width: 110, height: 62)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(isDark ? Color.white.opacity(0.12) : Color.black.opacity(0.08), lineWidth: 0.75)
            )
            
            VStack(alignment: .leading, spacing: 4) {
                Text(video.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(ThemeColor.textPrimary(for: colorScheme))
                    .lineLimit(2)
                Text(video.uploader)
                    .font(.system(size: 11.5))
                    .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                    .lineLimit(1)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(isDark ? Color.white.opacity(0.04) : Color.black.opacity(0.025))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06), lineWidth: 0.75)
        )
    }
    
    // MARK: - Configuration View (Pre-download)
    @ViewBuilder
    private var configView: some View {
        VStack(spacing: 14) {
            // Segment Video / Audio
            HStack(alignment: .center, spacing: 14) {
                Text("Định dạng")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                    .frame(width: 76, alignment: .leading)
                
                HStack(spacing: 8) {
                    formatButton(
                        title: "Video MP4",
                        subtitle: "H.264 & AAC",
                        icon: "video.fill",
                        isSelected: !vm.isAudioOnly
                    ) {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            vm.isAudioOnly = false
                        }
                    }
                    
                    formatButton(
                        title: "Âm thanh MP3",
                        subtitle: "320 kbps",
                        icon: "waveform",
                        isSelected: vm.isAudioOnly
                    ) {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            vm.isAudioOnly = true
                        }
                    }
                }
            }
            
            // Quality Selector
            if !vm.isAudioOnly {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .center, spacing: 14) {
                        Text("Chất lượng")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                            .frame(width: 76, alignment: .leading)
                        
                        videoQualityButtons
                    }
                    
                    HStack(spacing: 5) {
                        Text("H.264 và AAC, mở được bằng QuickTime trên Mac và iPhone")
                            .font(.system(size: 11))
                            .foregroundColor(ThemeColor.textSecondary(for: colorScheme).opacity(0.85))
                    }
                    .padding(.leading, 90)
                }
            } else {
                HStack(alignment: .center, spacing: 14) {
                    Text("Chất lượng")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                        .frame(width: 76, alignment: .leading)
                    
                    audioQualityBadge
                }
            }
            
            // Primary Download Button
            primaryDownloadButton
        }
    }
    
    @ViewBuilder
    private var videoQualityButtons: some View {
        HStack(spacing: 6) {
            ForEach([("1080", "1080p FHD"), ("720", "720p HD"), ("480", "480p"), ("360", "360p")], id: \.0) { item in
                qualityButton(tier: item.0, label: item.1)
            }
        }
    }
    
    @ViewBuilder
    private func qualityButton(tier: String, label: String) -> some View {
        Button(label) {
            withAnimation(.easeInOut(duration: 0.15)) {
                vm.selectedTier = tier
            }
        }
        .buttonStyle(ChoiceButtonStyle(isSelected: vm.selectedTier == tier, height: 30))
    }
    
    @ViewBuilder
    private var audioQualityBadge: some View {
        HStack(spacing: 7) {
            Image(systemName: "music.note")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(ThemeColor.textPrimary(for: colorScheme))
            Text("MP3 320 kbps, mở được bằng Apple Music")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(ThemeColor.textPrimary(for: colorScheme).opacity(0.9))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .frame(height: 30)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(isDark ? Color.white.opacity(0.06) : Color.black.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08), lineWidth: 0.75)
        )
    }
    
    @ViewBuilder
    private var primaryDownloadButton: some View {
        Button(action: startDownload) {
            Text(vm.isAudioOnly ? "Tải MP3 320 kbps" : "Tải MP4 \(vm.selectedTier)p")
        }
        .buttonStyle(UpdateButtonStyle(isPrimary: true, fillsWidth: true, height: 36))
        .keyboardShortcut(.defaultAction)
    }
    
    // MARK: - Live Download Progress View
    @ViewBuilder
    private var progressView: some View {
        let item = currentItem
        let isComplete = item?.isComplete == true
        let isError = item?.isError == true
        let progress = item?.progress ?? 0.0
        let pctInt = Int(progress * 100)
        
        VStack(alignment: .leading, spacing: 14) {
            // Header: Status & Percentage
            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: 7) {
                    if isComplete {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(ThemeColor.textPrimary(for: colorScheme))
                            .font(.system(size: 15, weight: .bold))
                        Text("Đã tải xong")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(ThemeColor.textPrimary(for: colorScheme))
                    } else if isError {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundColor(Color(red: 1.0, green: 0.35, blue: 0.35))
                            .font(.system(size: 15, weight: .bold))
                        Text("Tải thất bại")
                            .font(.system(size: 13.5, weight: .bold))
                            .foregroundColor(Color(red: 1.0, green: 0.35, blue: 0.35))
                    } else {
                        Image(systemName: "arrow.down.circle.fill")
                            .foregroundColor(ThemeColor.textPrimary(for: colorScheme))
                            .font(.system(size: 15, weight: .bold))
                        Text(item?.statusText.isEmpty == false ? item!.statusText : "Đang kết nối & tải...")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(ThemeColor.textPrimary(for: colorScheme))
                            .lineLimit(1)
                    }
                }
                
                Spacer()
                
                Text("\(pctInt)%")
                    .font(.system(size: 14, weight: .semibold))
                    .monospacedDigit()
                    .foregroundColor(isError ? Color(red: 1.0, green: 0.35, blue: 0.35) : ThemeColor.textPrimary(for: colorScheme))
            }
            
            // Progress Bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06))
                    
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isError ? Color(red: 1.0, green: 0.35, blue: 0.35) : ThemeColor.textPrimary(for: colorScheme))
                        .frame(width: max(8, geo.size.width * CGFloat(min(1.0, max(0.0, progress)))))
                        .animation(.linear(duration: 0.25), value: progress)
                }
            }
            .frame(height: 8)
            
            // Metrics
            HStack(spacing: 12) {
                if let speed = item?.speed, !speed.isEmpty {
                    Label(speed, systemImage: "bolt.fill")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                }
                if let size = item?.totalSize, !size.isEmpty {
                    Label(size, systemImage: "internaldrive")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                }
                if let eta = item?.eta, !eta.isEmpty {
                    Label("Còn \(eta)", systemImage: "clock")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                }
                Spacer()
            }
            .padding(.top, 2)
            
            if isError, let err = item?.errorMessage, !err.isEmpty {
                Text(err)
                    .font(.system(size: 11))
                    .foregroundColor(Color(red: 1.0, green: 0.4, blue: 0.4))
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.red.opacity(isDark ? 0.15 : 0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            
            // Action Buttons
            HStack(spacing: 10) {
                if isComplete {
                    completeActions(item: item)
                } else if isError {
                    errorActions
                } else {
                    inProgressActions
                }
            }
            .padding(.top, 4)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(isDark ? Color.white.opacity(0.04) : Color.black.opacity(0.025))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.06), lineWidth: 0.75)
        )
    }
    
    @ViewBuilder
    private func completeActions(item: DownloadItem?) -> some View {
        Button(action: {
            if let item = item {
                downloadManager.openFile(for: item)
            }
        }) {
            Text("Phát ngay")
        }
        .buttonStyle(UpdateButtonStyle(isPrimary: true, fillsWidth: true, height: 32))
        
        Button(action: {
            if let item = item {
                downloadManager.openFileInFinder(for: item)
            }
        }) {
            Text("Mở trong Finder")
        }
        .buttonStyle(UpdateButtonStyle(isPrimary: false, fillsWidth: false, height: 32))
        
        dismissButton(title: "Đóng")
    }
    
    @ViewBuilder
    private var errorActions: some View {
        Button(action: {
            vm.isStarted = false
            vm.currentDownloadId = nil
        }) {
            Text("Thử lại")
        }
        .buttonStyle(UpdateButtonStyle(isPrimary: true, fillsWidth: true, height: 32))
        
        dismissButton(title: "Đóng")
    }
    
    @ViewBuilder
    private var inProgressActions: some View {
        Button(action: { dismiss() }) {
            Text("Tải trong nền")
        }
        .buttonStyle(UpdateButtonStyle(isPrimary: false, fillsWidth: true, height: 32))
        
        if let id = vm.currentDownloadId {
            Button(action: {
                downloadManager.cancelDownload(id: id)
            }) {
                Text("Hủy")
            }
            .buttonStyle(UpdateButtonStyle(isPrimary: false, fillsWidth: false, height: 32))
        }
    }
    
    @ViewBuilder
    private func dismissButton(title: String) -> some View {
        Button(action: { dismiss() }) {
            Text(title)
        }
        .buttonStyle(UpdateButtonStyle(isPrimary: false, fillsWidth: false, height: 32))
    }
    
    // MARK: - Footer: Folder Link
    @ViewBuilder
    private var footerView: some View {
        HStack {
            Text("Lưu tại: ~/Downloads/YouTube_Adfree")
                .font(.system(size: 11))
                .foregroundColor(ThemeColor.textSecondary(for: colorScheme).opacity(0.75))
            Spacer()
            Button(action: { DownloadManager.shared.openDownloadFolder() }) {
                HStack(spacing: 3) {
                    Text("Mở thư mục")
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 9.5, weight: .semibold))
                }
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(ThemeColor.textPrimary(for: colorScheme).opacity(0.85))
            }
            .buttonStyle(.plain)
        }
    }
    
    // MARK: - Format Button Helper
    @ViewBuilder
    private func formatButton(
        title: String,
        subtitle: String,
        icon: String,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                    Text(subtitle)
                        .font(.system(size: 9.5, weight: .medium))
                        .opacity(0.7)
                }
            }
        }
        .buttonStyle(ChoiceButtonStyle(isSelected: isSelected, height: 38))
    }
    
    private func startDownload() {
        let id = DownloadManager.shared.startDownload(video: video, quality: vm.selectedTier, isAudioOnly: vm.isAudioOnly)
        vm.currentDownloadId = id
        withAnimation(.easeInOut(duration: 0.2)) {
            vm.isStarted = true
        }
    }
}
