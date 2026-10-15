import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var app: AppState
    @EnvironmentObject var router: AppRouter

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            detail.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 760, minHeight: 520)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 30, height: 30)
                Text("Quench").font(.system(size: 17, weight: .bold, design: .rounded))
            }
            .padding(.horizontal, 12).padding(.top, 34).padding(.bottom, 14)

            ForEach(SettingsSection.allCases) { section in
                Button { router.section = section } label: {
                    HStack(spacing: 10) {
                        Image(systemName: section.symbol).frame(width: 20)
                        Text(section.rawValue).font(.system(size: 13, weight: .medium))
                        Spacer()
                    }
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .foregroundStyle(router.section == section ? Color.white : Color.primary)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(router.section == section ? AnyShapeStyle(Theme.gradient) : AnyShapeStyle(Color.clear)))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(router.section == section ? .isSelected : [])
            }
            Spacer()
            statusFooter
        }
        .padding(.horizontal, 10).padding(.bottom, 14)
        .frame(width: 200)
        .background(Color(nsColor: .controlBackgroundColor).opacity(0.6))
    }

    private var statusFooter: some View {
        let s = app.statusLine()
        return VStack(alignment: .leading, spacing: 2) {
            Text(s.title).font(.system(size: 11, weight: .semibold))
            if let d = s.detail { Text(d).font(.system(size: 11)).foregroundStyle(.secondary) }
        }
        .padding(10).frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.06)))
    }

    @ViewBuilder private var detail: some View {
        switch router.section {
        case .general: GeneralPane()
        case .schedule: SchedulePane()
        case .popup: PopupPane()
        case .messages: MessagesPane()
        case .stats: StatsPane()
        case .about: AboutPane()
        }
    }
}
