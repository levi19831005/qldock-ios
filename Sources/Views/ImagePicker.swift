import SwiftUI
import UIKit

/// 系统相册选择器（UIImagePickerController，兼容 iOS 15）
struct ImagePicker: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    @Environment(\.presentationMode) private var presentationMode

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.allowsEditing = true
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker

        init(_ parent: ImagePicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let edited = info[.editedImage] as? UIImage {
                parent.image = edited
            } else if let original = info[.originalImage] as? UIImage {
                parent.image = original
            }
            parent.presentationMode.wrappedValue.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.presentationMode.wrappedValue.dismiss()
        }
    }
}

/// 修改昵称
struct NicknameEditView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""
    @State private var loaded = false

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                QLCard {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("昵称").font(.caption).foregroundColor(QLTheme.desc)
                        TextField("输入昵称", text: $draft)
                            .font(.system(size: QLTheme.fs(16)))
                            .autocapitalization(.none)
                            .disableAutocorrection(true)
                    }
                    .padding(15)
                }

                Button {
                    app.saveNickname(draft)
                    dismiss()
                } label: {
                    Text("保存")
                        .font(.system(size: QLTheme.fs(16), weight: .medium))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(QLTheme.primary)
                        .cornerRadius(10)
                }
                .buttonStyle(.plain)

                Button {
                    app.saveNickname("")
                    dismiss()
                } label: {
                    Text("恢复为面板账号名")
                        .font(.system(size: QLTheme.fs(15)))
                        .foregroundColor(QLTheme.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(QLTheme.cardBackground)
                        .cornerRadius(10)
                }
                .buttonStyle(.plain)
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground.ignoresSafeArea())
        .navigationTitle("修改昵称")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("取消") { dismiss() }.foregroundColor(.white)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            draft = app.nickname
        }
    }
}
