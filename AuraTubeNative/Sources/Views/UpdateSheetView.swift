import SwiftUI
import AppKit

/// The one button style for everything about updates. Flat and monochrome: the primary action is
/// ink on light and paper on dark, the secondary one a faint neutral fill.
struct UpdateButtonStyle: ButtonStyle {
    var isPrimary: Bool
    @Environment(\.colorScheme) private var colorScheme
    
    func makeBody(configuration: Configuration) -> some View {
        let isDark = colorScheme == .dark
        let ink = isDark ? Color.white : Color.black
        configuration.label
            .font(.system(size: 12.5, weight: isPrimary ? .semibold : .medium))
            .foregroundColor(isPrimary ? (isDark ? Color(white: 0.08) : .white) : ThemeColor.textPrimary(for: colorScheme))
            .fixedSize()
            .padding(.horizontal, 14)
            .frame(height: 28)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isPrimary ? (isDark ? Color(white: 0.96) : Color(white: 0.09)) : ink.opacity(0.07))
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

public struct UpdateSheetView: View {
    @ObservedObject private var updateService = UpdateService.shared
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    
    public init() {}
    
    private var isDark: Bool {
        colorScheme == .dark
    }
    
    private var appIcon: NSImage? {
        if let img = NSImage(contentsOfFile: "/Users/admin/Documents/Code/AuraTube/assets/icon.png") {
            return img
        }
        if let img = NSImage(contentsOfFile: "/Users/tungnguyen/Code/Youtube/assets/icon.png") {
            return img
        }
        return NSApplication.shared.applicationIconImage
    }
    
    private var sheetWidth: CGFloat {
        switch updateService.status {
        case .available:
            return 540
        default:
            return 460
        }
    }
    
    public var body: some View {
        VStack(spacing: 0) {
            switch updateService.status {
            case .checking, .idle:
                checkingView
            case .upToDate(let version):
                upToDateView(version: version)
            case .available(let update):
                availableView(update: update)
            case .downloading(let progress, let written, let total):
                downloadingView(progress: progress, written: written, total: total)
            case .readyToInstall(let zipUrl, let update):
                readyToInstallView(zipUrl: zipUrl, update: update)
            case .installing:
                installingView
            case .error(let message):
                errorView(message: message)
            }
        }
        .padding(24)
        .frame(width: sheetWidth)
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: sheetWidth)
        .sheetSurface()
    }
    
    // MARK: - App Icon View
    @ViewBuilder
    private var iconView: some View {
        VStack {
            if let icon = appIcon {
                Image(nsImage: icon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 64, height: 64)
            }
            Spacer()
        }
        .frame(width: 64)
        .padding(.top, 4)
    }
    
    // MARK: - 1. Available View (Apple HIG Native Software Update)
    private func availableView(update: AppUpdateInfo) -> some View {
        HStack(alignment: .top, spacing: 20) {
            iconView
            
            VStack(alignment: .leading, spacing: 14) {
                // Header Titles
                VStack(alignment: .leading, spacing: 4) {
                    Text("Có bản cập nhật mới cho AuraTube")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(ThemeColor.textPrimary(for: colorScheme))
                    
                    Text("AuraTube v\(update.version) hiện đã sẵn sàng tải về. Bạn đang sử dụng phiên bản v\(updateService.currentVersion).")
                        .font(.system(size: 12.5))
                        .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                        .lineSpacing(2)
                }
                
                // Release Notes Label
                Text("Nội dung cập nhật:")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(ThemeColor.textPrimary(for: colorScheme).opacity(0.85))
                
                // Recessed Frosted Glass Plate for Release Notes
                ScrollView(.vertical, showsIndicators: true) {
                    VStack(alignment: .leading, spacing: 8) {
                        let lines = update.releaseNotes.components(separatedBy: "\n").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                        ForEach(lines.indices, id: \.self) { idx in
                            let line = lines[idx]
                            HStack(alignment: .top, spacing: 8) {
                                Text("•")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(isDark ? Color.white.opacity(0.40) : Color.black.opacity(0.35))
                                
                                let cleaned = line.replacingOccurrences(of: "^[•\\-\\s]+", with: "", options: .regularExpression)
                                Text(cleaned)
                                    .font(.system(size: 12))
                                    .foregroundColor(ThemeColor.textPrimary(for: colorScheme).opacity(0.92))
                                    .lineSpacing(2.5)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 140)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(isDark ? Color.white.opacity(0.04) : Color.black.opacity(0.03))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(isDark ? Color.white.opacity(0.09) : Color.black.opacity(0.08), lineWidth: 0.75)
                )
                
                // Bottom Row: Auto-check toggle & macOS Standard Action Buttons
                HStack(alignment: .center) {
                    Toggle("Tự động kiểm tra bản cập nhật", isOn: $updateService.autoCheckEnabled)
                        .toggleStyle(.checkbox)
                        .font(.system(size: 11))
                        .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                    
                    Spacer()
                    
                    // Secondary Button: "Để sau"
                    Button("Để sau") { dismiss() }
                        .buttonStyle(UpdateButtonStyle(isPrimary: false))
                        .keyboardShortcut(.cancelAction)
                    
                    // Primary Button: "Cập nhật ngay"
                    Button("Cập nhật ngay") { updateService.startDownload(update: update) }
                        .buttonStyle(UpdateButtonStyle(isPrimary: true))
                        .keyboardShortcut(.defaultAction)
                }
                .padding(.top, 4)
            }
        }
    }
    
    // MARK: - 2. Checking View
    private var checkingView: some View {
        HStack(alignment: .top, spacing: 20) {
            iconView
            
            VStack(alignment: .leading, spacing: 14) {
                Text("Đang kiểm tra bản cập nhật mới...")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(ThemeColor.textPrimary(for: colorScheme))
                
                Text("AuraTube đang kết nối tới máy chủ cập nhật để kiểm tra các cải tiến mới nhất.")
                    .font(.system(size: 12.5))
                    .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                    .lineSpacing(2)
                
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Phiên bản hiện tại: v\(updateService.currentVersion)")
                        .font(.system(size: 12))
                        .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                }
                .padding(.vertical, 8)
                
                HStack {
                    Spacer()
                    Button("Hủy") { dismiss() }
                        .buttonStyle(UpdateButtonStyle(isPrimary: false))
                }
            }
        }
    }
    
    // MARK: - 3. Up To Date View
    private func upToDateView(version: String) -> some View {
        HStack(alignment: .top, spacing: 20) {
            iconView
            
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(ThemeColor.textPrimary(for: colorScheme))
                        .font(.system(size: 15))
                    Text("AuraTube đã là phiên bản mới nhất")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(ThemeColor.textPrimary(for: colorScheme))
                }
                
                Text("Bạn đang trải nghiệm phiên bản v\(version) mượt mà nhất với đầy đủ tính năng tối ưu theo chuẩn Apple HIG.")
                    .font(.system(size: 12.5))
                    .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                    .lineSpacing(2)
                
                HStack {
                    Toggle("Tự động kiểm tra bản cập nhật", isOn: $updateService.autoCheckEnabled)
                        .toggleStyle(.checkbox)
                        .font(.system(size: 11))
                        .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                    
                    Spacer()
                    
                    Button("Đóng") { dismiss() }
                        .buttonStyle(UpdateButtonStyle(isPrimary: false))
                        .keyboardShortcut(.defaultAction)
                }
                .padding(.top, 6)
            }
        }
    }
    
    // MARK: - 4. Downloading View
    private func downloadingView(progress: Double, written: Int64, total: Int64) -> some View {
        HStack(alignment: .top, spacing: 20) {
            iconView
            
            VStack(alignment: .leading, spacing: 14) {
                Text("Đang tải bản cập nhật AuraTube...")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(ThemeColor.textPrimary(for: colorScheme))
                
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: progress, total: 1.0)
                        .progressViewStyle(.linear)
                        .tint(ThemeColor.textPrimary(for: colorScheme))
                    
                    HStack {
                        Text("\(Int(progress * 100))%")
                            .font(.system(size: 11.5, weight: .semibold))
                            .monospacedDigit()
                            .foregroundColor(ThemeColor.textPrimary(for: colorScheme))
                        
                        Spacer()
                        
                        if total > 0 {
                            Text("\(ByteCountFormatter.string(fromByteCount: written, countStyle: .file)) / \(ByteCountFormatter.string(fromByteCount: total, countStyle: .file))")
                                .font(.system(size: 11))
                                .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                        }
                    }
                }
                .padding(.vertical, 4)
                
                HStack {
                    Spacer()
                    Button("Hủy tải") { updateService.cancelDownload() }
                        .buttonStyle(UpdateButtonStyle(isPrimary: false))
                }
            }
        }
    }
    
    // MARK: - 5. Ready To Install View
    private func readyToInstallView(zipUrl: URL, update: AppUpdateInfo) -> some View {
        HStack(alignment: .top, spacing: 20) {
            iconView
            
            VStack(alignment: .leading, spacing: 14) {
                Text("Bản cập nhật đã sẵn sàng cài đặt!")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(ThemeColor.textPrimary(for: colorScheme))
                
                Text("AuraTube v\(update.version) đã được tải xuống và kiểm tra tính toàn vẹn. Hãy cài đặt và khởi động lại ứng dụng.")
                    .font(.system(size: 12.5))
                    .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                    .lineSpacing(2)
                
                HStack(alignment: .center) {
                    Spacer()
                    
                    Button("Để sau") { dismiss() }
                        .buttonStyle(UpdateButtonStyle(isPrimary: false))
                    
                    Button("Cài đặt & Khởi động lại") { updateService.installAndRelaunch(zipUrl: zipUrl) }
                        .buttonStyle(UpdateButtonStyle(isPrimary: true))
                        .keyboardShortcut(.defaultAction)
                }
                .padding(.top, 6)
            }
        }
    }
    
    // MARK: - 6. Installing View
    private var installingView: some View {
        HStack(alignment: .top, spacing: 20) {
            iconView
            
            VStack(alignment: .leading, spacing: 14) {
                Text("Đang cài đặt và khởi động lại...")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(ThemeColor.textPrimary(for: colorScheme))
                
                Text("AuraTube đang được cập nhật và sẽ tự khởi động lại trong giây lát.")
                    .font(.system(size: 12.5))
                    .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                    .lineSpacing(2)
                
                HStack(spacing: 10) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Đang giải nén và thay thế phiên bản...")
                        .font(.system(size: 12))
                        .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                }
                .padding(.vertical, 8)
            }
        }
    }
    
    // MARK: - 7. Error View
    private func errorView(message: String) -> some View {
        HStack(alignment: .top, spacing: 20) {
            iconView
            
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                        .font(.system(size: 15))
                    Text(updateService.lastInstallFailed ? "Cập nhật chưa hoàn tất" : "Không thể kiểm tra cập nhật")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(ThemeColor.textPrimary(for: colorScheme))
                }
                
                Text(message)
                    .font(.system(size: 12.5))
                    .foregroundColor(ThemeColor.textSecondary(for: colorScheme))
                    .lineSpacing(2)
                
                HStack {
                    Spacer()
                    
                    Button("Đóng") { dismiss() }
                        .buttonStyle(UpdateButtonStyle(isPrimary: false))
                    
                    if updateService.lastInstallFailed {
                        Button("Tải thủ công") { updateService.openReleasesPage() }
                            .buttonStyle(UpdateButtonStyle(isPrimary: false))
                    }
                    
                    Button("Thử lại") { updateService.checkForUpdates(isUserInitiated: true) }
                        .buttonStyle(UpdateButtonStyle(isPrimary: true))
                }
                .padding(.top, 6)
            }
        }
    }
}
