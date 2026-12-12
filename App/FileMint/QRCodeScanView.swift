import FileMintCore
import SwiftUI

struct QRCodeScanView: View {
    @ObservedObject var model: QRCodeScanController
    private var chinese: Bool { model.language.resolved() == .chinese }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                MintPanelHeading(title: model.title, symbol: MenuIconSlot.scanQRCode.defaultSymbolName)
                Spacer()
                if model.isScanning { ProgressView().controlSize(.small) }
                Text(status).font(.callout).monospacedDigit().foregroundStyle(FileMintStyle.muted)
            }.padding(.horizontal, 20).padding(.vertical, 12)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(model.results) { image in
                        VStack(alignment: .leading, spacing: 9) {
                            Label(image.name, systemImage: "photo")
                                .font(.system(size: 12, weight: .medium)).foregroundStyle(FileMintStyle.muted)
                                .lineLimit(1).truncationMode(.middle).help(image.name)
                            if let error = image.error {
                                Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.red)
                            } else if image.codes.isEmpty {
                                Text(chinese ? "未识别到二维码，请尝试更清晰、完整的图片。" :
                                     "No QR code found. Try a clearer image showing the entire code.")
                            } else {
                                ForEach(image.codes.indices, id: \.self) { index in
                                    if index > 0 { Divider() }
                                    if let value = image.codes[index] {
                                        codeRow(value, image: image.id, index: index)
                                    } else {
                                        Text(chinese ? "已检测到二维码，但无法读取文字内容。" :
                                             "QR code detected, but its text could not be read.")
                                    }
                                }
                            }
                        }.mintSurface()
                    }
                }.padding(.horizontal, 20).padding(.vertical, 6)
            }
            if let message = model.message {
                Label(message, systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 20)
            }
            HStack(spacing: 12) {
                if model.copyFailed {
                    Text(FileInfoText.copyFailed.text(model.language)).font(.callout).foregroundStyle(.red)
                } else {
                    Label(chinese ? "仅在本机识别，不会自动打开链接" : "Scanned locally. Links never open automatically.",
                          systemImage: "lock.shield")
                        .font(.caption).foregroundStyle(FileMintStyle.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button((model.isScanning ? FileInfoText.cancel : .close).text(model.language)) { model.close() }
                    .buttonStyle(MintButtonStyle()).keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("scanQRCode.close")
            }.padding(.horizontal, 20).padding(.vertical, 14)
        }.foregroundStyle(FileMintStyle.ink).background(FileMintStyle.background)
    }

    private var status: String {
        if model.isScanning {
            return chinese ? "正在扫描 \(model.results.count) / \(model.total)" : "Scanning \(model.results.count) / \(model.total)"
        }
        if model.results.allSatisfy({ $0.error != nil }) {
            return chinese ? "扫描失败" : "Scan failed"
        }
        if model.message != nil {
            return chinese ? "扫描已停止" : "Scan stopped"
        }
        let count = model.results.reduce(0) { $0 + $1.codes.count }
        return chinese ? "检测到 \(count) 个二维码" : "\(count) QR \(count == 1 ? "code" : "codes") detected"
    }

    private func codeRow(_ value: String, image: Int, index: Int) -> some View {
        let copied = model.copied?.image == image && model.copied?.code == index
        return HStack(alignment: .top, spacing: 12) {
            Text(verbatim: value).textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
            Button { model.copy(image: image, code: index) } label: {
                Label(copied ? FileInfoText.copied.text(model.language) : (chinese ? "拷贝" : "Copy"),
                      systemImage: copied ? "checkmark" : "doc.on.doc")
            }.buttonStyle(MintButtonStyle(primary: !copied)).fixedSize()
                .accessibilityLabel(chinese ? "拷贝第 \(image + 1) 张图片的第 \(index + 1) 个二维码" :
                    "Copy QR code \(index + 1) from image \(image + 1)")
                .accessibilityIdentifier("scanQRCode.copy.\(image).\(index)")
        }
    }
}
