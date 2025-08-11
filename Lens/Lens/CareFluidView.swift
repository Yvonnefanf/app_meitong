import SwiftUI
import Combine



struct CareFluidView: View {
    @ObservedObject var lensManager: LensManager
    var careFluidToEdit: CareFluidItem? = nil
    
    @State private var frequency = 4 // 更换频率（天）
    @State private var changeStartDate = Date() // 最新更换时间
    @State private var showingSuccess = false
    @State private var keyboardHeight: CGFloat = 0
    
    let onDismiss: (CareFluidItem) -> Void
    
    // 自定义粉色
    private let customPink = Color(red: 219/255, green: 105/255, blue: 147/255)
    // 更深的粉色用于成功提示
    private let deepPink = Color(red: 180/255, green: 80/255, blue: 120/255)
    
    // 检测设备类型
    private var isIPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }
    
    // 弹窗高度
    private var popupHeight: CGFloat {
        // 根据设备类型调整高度
        if isIPad {
            return 320 // iPad上简化后高度
        } else {
            return 280 // iPhone上简化后高度
        }
    }
    
    // 弹窗宽度
    private var popupWidth: CGFloat {
        let screenWidth = UIScreen.main.bounds.width
        
        if isIPad {
            // iPad上使用更宽的弹窗
            return min(480, screenWidth - 64)
        } else {
            // iPhone上保持原宽度
            return min(360, screenWidth - 32)
        }
    }
    
    // 计算弹窗的Y轴位置
    private func popupYPosition(in geometry: GeometryProxy) -> CGFloat {
        let screenHeight = geometry.size.height
        let defaultCenterY = screenHeight / 2
        
        // 根据设备类型调整垂直偏移量
        let verticalOffset: CGFloat
        if isIPad {
            // iPad上稍微靠上一些
            verticalOffset = -screenHeight * 0.08
        } else {
            // iPhone上根据屏幕高度调整
            if screenHeight > 800 {
                // 大屏幕iPhone（Pro Max等）
                verticalOffset = -screenHeight * 0.1
            } else {
                // 普通iPhone
                verticalOffset = -screenHeight * 0.06
            }
        }
        
        return defaultCenterY + verticalOffset + keyboardOffset
    }
    
    // 根据设备调整键盘避让策略
    private var keyboardOffset: CGFloat {
        guard keyboardHeight > 0 else { return 0 }
        
        let screenHeight = UIScreen.main.bounds.height
        let safeAreaBottom = UIApplication.shared.windows.first?.safeAreaInsets.bottom ?? 0
        
        // 计算弹窗默认中心位置（带有向上偏移）
        let defaultCenterY = screenHeight / 2
        let verticalOffset: CGFloat
        if isIPad {
            verticalOffset = -screenHeight * 0.08
        } else {
            verticalOffset = screenHeight > 800 ? -screenHeight * 0.1 : -screenHeight * 0.06
        }
        
        let adjustedCenterY = defaultCenterY + verticalOffset
        let popupBottomY = adjustedCenterY + popupHeight / 2
        
        // 计算键盘顶部位置
        let keyboardTopY = screenHeight - keyboardHeight - safeAreaBottom
        
        // 如果弹窗底部会被键盘遮挡，计算需要的偏移量
        if popupBottomY > keyboardTopY {
            let overlap = popupBottomY - keyboardTopY
            return -(overlap + 20) // 额外20px间距
        }
        
        return 0
    }
    
    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 8) {
                // 标题
                Text("护理液记录")
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(customPink)
                    .padding(.top, 4)
                
                // 护理液图标
                Image("water")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 90, height: 75)
                    .foregroundColor(customPink)
                    .padding(.top, -10)
                
                // 更换频率设置
                VStack(alignment: .leading, spacing: 8) {
                    Text("更换频率（天）")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(customPink.opacity(0.8))
                        
                    HStack {
                        Button(action: { if frequency > 1 { frequency -= 1 } }) {
                            Image(systemName: "minus.circle.fill")
                                .font(.title2)
                                .foregroundColor(customPink)
                        }
                        
                        Text("\(frequency)")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(customPink)
                            .frame(minWidth: 60)
                        
                        Button(action: { frequency += 1 }) {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .foregroundColor(customPink)
                        }
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.horizontal, 16)
                
                // 最新更换时间设置
                VStack(alignment: .leading, spacing: 8) {
                    Text("最新更换时间")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(customPink.opacity(0.8))
                        
                    DatePicker("", selection: $changeStartDate, displayedComponents: .date)
                        .datePickerStyle(WheelDatePickerStyle())
                        .labelsHidden()
                        .scaleEffect(0.8)
                        .frame(height: 100)
                        .environment(\.locale, Locale(identifier: "zh_CN"))
                }
                .padding(.horizontal, 16)
                

                
                // 按钮组
                HStack(spacing: 8) {
                    Button(action: { onDismiss(CareFluidItem(frequency: frequency, changeStartDate: changeStartDate)) }) {
                        Text("取消")
                            .font(.system(size: 14))
                            .fontWeight(.medium)
                            .foregroundColor(customPink.opacity(0.7))
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(customPink.opacity(0.1))
                            .cornerRadius(6)
                    }
                    
                    Button(action: saveCareFluid) {
                        Text(careFluidToEdit == nil ? "保存" : "更新")
                            .font(.system(size: 14))
                            .fontWeight(.medium)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(isFormValid ? customPink.opacity(0.8) : customPink.opacity(0.4))
                            .cornerRadius(6)
                    }
                    .disabled(!isFormValid)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
                
                Spacer()
            }
            .background(Color.white)
            .cornerRadius(12)
            .shadow(color: customPink.opacity(0.2), radius: 16, x: 0, y: 8)
            .padding(16)
            .frame(width: popupWidth)
            .frame(height: popupHeight)
            .position(
                x: geometry.size.width / 2,
                y: popupYPosition(in: geometry)
            )
            .animation(.easeInOut(duration: 0.3), value: keyboardHeight)
        }
        .onAppear {
            // 监听键盘事件
            startKeyboardMonitoring()
        }
        .onDisappear {
            stopKeyboardMonitoring()
        }
        .overlay(
            // 成功提示
            Group {
                if showingSuccess {
                    VStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 32))
                            .foregroundColor(deepPink)
                        Text("保存成功！")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(deepPink)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color.white)
                    .cornerRadius(10)
                    .shadow(color: deepPink.opacity(0.2), radius: 8, x: 0, y: 4)
                }
            }
        )
    }
    
    // 表单验证
    private var isFormValid: Bool {
        return frequency > 0
    }
    
    private func startKeyboardMonitoring() {
        NotificationCenter.default.addObserver(
            forName: UIResponder.keyboardWillShowNotification,
            object: nil,
            queue: .main
        ) { notification in
            if let keyboardFrame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect {
                keyboardHeight = keyboardFrame.height
            }
        }
        
        NotificationCenter.default.addObserver(
            forName: UIResponder.keyboardWillHideNotification,
            object: nil,
            queue: .main
        ) { _ in
            keyboardHeight = 0
        }
    }
    
    private func stopKeyboardMonitoring() {
        NotificationCenter.default.removeObserver(self, name: UIResponder.keyboardWillShowNotification, object: nil)
        NotificationCenter.default.removeObserver(self, name: UIResponder.keyboardWillHideNotification, object: nil)
    }
    
    private func saveCareFluid() {
        guard frequency > 0 else { return }
        let careFluid: CareFluidItem
        if let old = careFluidToEdit {
            // 编辑模式，更新原对象
            careFluid = CareFluidItem(
                id: old.id, 
                createdDate: old.createdDate, 
                changeStartDate: changeStartDate,
                frequency: frequency
            )
            lensManager.updateCareFluid(careFluid)
        } else {
            // 新增
            careFluid = CareFluidItem(
                frequency: frequency, 
                changeStartDate: changeStartDate
            )
            lensManager.addCareFluid(careFluid)
        }
        // 显示成功提示
        showingSuccess = true
        // 1.5秒后自动关闭
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            onDismiss(careFluid)
        }
    }

    // 初始化表单
    init(lensManager: LensManager, careFluidToEdit: CareFluidItem? = nil, onDismiss: @escaping (CareFluidItem) -> Void) {
        self.lensManager = lensManager
        self.careFluidToEdit = careFluidToEdit
        self.onDismiss = onDismiss
        if let careFluid = careFluidToEdit {
            _frequency = State(initialValue: careFluid.frequency)
            _changeStartDate = State(initialValue: careFluid.changeStartDate)
        }
    }
}

#Preview {
    ZStack {
        Color(red: 219/255, green: 105/255, blue: 147/255).opacity(0.1)
            .ignoresSafeArea()
        
        CareFluidView(lensManager: LensManager.shared, onDismiss: { _ in })
    }
} 
