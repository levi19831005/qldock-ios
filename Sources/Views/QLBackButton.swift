import SwiftUI
import UIKit

/// 自定义返回按钮（白色左箭头）。
/// 系统返回按钮的箭头走 SwiftUI 默认 accent 色（蓝），不随主题色变化，因此统一换成自绘的白色箭头。
struct QLBackButtonModifier: ViewModifier {
    @Environment(\.presentationMode) private var presentationMode
    var showsBack: Bool = true

    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden(showsBack)
            .background(QLInteractivePopEnabler().frame(width: 0, height: 0))
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    if showsBack {
                        Button {
                            presentationMode.wrappedValue.dismiss()
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: QLTheme.fs(17), weight: .semibold))
                                .foregroundColor(.white)
                                .frame(width: 36, height: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
    }
}

extension View {
    /// 白色返回箭头；showsBack = false 时不显示（如 tab 根页面 / sheet 根页面）
    func qlBackButton(_ showsBack: Bool = true) -> some View {
        modifier(QLBackButtonModifier(showsBack: showsBack))
    }
}

/// 隐藏系统返回按钮后恢复右滑返回手势
struct QLInteractivePopEnabler: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController { Helper() }
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}

    final class Helper: UIViewController, UIGestureRecognizerDelegate {
        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            enablePopGesture()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            enablePopGesture()
        }

        private func enablePopGesture() {
            guard let nav = navigationController else { return }
            nav.interactivePopGestureRecognizer?.delegate = self
            nav.interactivePopGestureRecognizer?.isEnabled = true
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            (navigationController?.viewControllers.count ?? 0) > 1
        }
    }
}
