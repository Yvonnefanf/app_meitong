import SwiftUI

struct SwipeableCardView<Content: View>: View {
    let content: Content
    let onDelete: () -> Void
    let onEdit: () -> Void
    let onRestore: (() -> Void)? // 恢复功能回调
    let lens: LensItem? // 添加lens参数
    let lensManager: LensManager? // 添加lensManager参数
    let isHistoryView: Bool // 是否是历史记录视图

    @State private var offset: CGFloat = 0
    @State private var contentHeight: CGFloat = 80 // 默认高度
    @State private var isHorizontalDrag = false // 是否是横滑手势
    @State private var showingEditView = false // 显示编辑视图

    private let swipeThreshold: CGFloat = -80 // 滑出多少距离显示按钮

    init(@ViewBuilder content: () -> Content,
         onDelete: @escaping () -> Void,
         onEdit: @escaping () -> Void,
         onRestore: (() -> Void)? = nil,
         lens: LensItem? = nil,
         lensManager: LensManager? = nil,
         isHistoryView: Bool = false) {
        self.content = content()
        self.onDelete = onDelete
        self.onEdit = onEdit
        self.onRestore = onRestore
        self.lens = lens
        self.lensManager = lensManager
        self.isHistoryView = isHistoryView
    }

    var body: some View {
        ZStack(alignment: .trailing) {
            // 背后按钮
            HStack(spacing: 0) {
                Spacer()
                if isHistoryView {
                    // 历史记录视图：显示恢复和删除按钮
                    Button(action: {
                        withAnimation { offset = 0 }
                        onRestore?()
                    }) {
                        Label("恢复", systemImage: "arrow.counterclockwise")
                            .frame(width: 70, height: contentHeight)
                            .background(Color.gray)
                            .foregroundColor(.white)
                    }
                    Button(action: onDelete) {
                        Label("删除", systemImage: "trash")
                            .frame(width: 70, height: contentHeight)
                            .background(Color.red)
                            .foregroundColor(.white)
                    }
                } else {
                    // 普通视图：显示编辑和删除按钮
                    Button(action: {
                        withAnimation { offset = 0 }
                        if let lens = lens, let lensManager = lensManager {
                            showingEditView = true
                        } else {
                            onEdit()
                        }
                    }) {
                        Label("编辑", systemImage: "pencil")
                            .frame(width: 70, height: contentHeight)
                            .background(Color.blue)
                            .foregroundColor(.white)
                    }
                    Button(action: onDelete) {
                        Label("删除", systemImage: "trash")
                            .frame(width: 70, height: contentHeight)
                            .background(Color.red)
                            .foregroundColor(.white)
                    }
                }
            }
            .cornerRadius(12)

            // 前景内容
            content
                .background(Color.white)
                .cornerRadius(12)
                .offset(x: offset)
                .background(
                    GeometryReader { geo in
                        Color.clear
                            .onAppear { contentHeight = geo.size.height }
                            .onChange(of: geo.size.height) { newValue in
                                contentHeight = newValue
                            }
                    }
                )
                .simultaneousGesture(
                    DragGesture()
                        .onChanged { value in
                            let horizontal = abs(value.translation.width)
                            let vertical = abs(value.translation.height)
                            if !isHorizontalDrag {
                                isHorizontalDrag = horizontal > vertical && horizontal > 10
                            }
                            if isHorizontalDrag {
                                offset = value.translation.width
                            }
                        }
                        .onEnded { value in
                            if isHorizontalDrag {
                                if offset < swipeThreshold {
                                    offset = -140
                                } else {
                                    offset = 0
                                }
                            }
                            isHorizontalDrag = false
                        }
                )
        }
        .animation(.easeInOut(duration: 0.2), value: offset)
        .sheet(isPresented: $showingEditView) {
            if let lens = lens, let lensManager = lensManager {
                LensEditView(
                    lensManager: lensManager,
                    lens: lens,
                    onDismiss: {
                        showingEditView = false
                    }
                )
            }
        }
    }
} 