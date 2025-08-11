import SwiftUI
import Combine
import AVFoundation
import Photos

struct AddLensView: View {
    @ObservedObject var lensManager: LensManager
    var lensToEdit: LensItem? = nil
    @FocusState private var isNameFieldFocused: Bool
    @FocusState private var isStockCountFieldFocused: Bool
    
    @State private var lensName = ""
    @State private var selectedType: LensType = .daily
    @State private var startUsingNow = true // 是否立即开始使用
    @State private var customStartDate = Date() // 自定义开始时间
    @State private var showingSuccess = false
    @State private var keyboardHeight: CGFloat = 0
    @State private var stockCount: Int = 1
    @State private var showImagePicker = false
    @State private var capturedImage: UIImage? = nil
    @State private var showCamera = false
    @State private var showUsePhotoSheet = false
    @State private var enableCareFluidReminder = false // 是否添加护理液提醒
    @State private var showingCareFluidSettings = false // 是否显示护理液设置弹窗
    @State private var careFluidItem: CareFluidItem? = nil // 保存护理液设置
    
    let onDismiss: () -> Void
    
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
        return startUsingNow ? 400 : 320 // 固定高度，不因护理液设置而改变
    }
    
    // 弹窗宽度
    private var popupWidth: CGFloat {
        return min(360, UIScreen.main.bounds.width - 32) // 从320增加到360
    }
    
    // 弹窗不随键盘上移，始终居中
    private var keyboardOffset: CGFloat { 0 }
    
    var body: some View {
        GeometryReader { geometry in
            let shouldLiftForKeyboard = isNameFieldFocused || isStockCountFieldFocused
            let liftOffset: CGFloat = shouldLiftForKeyboard ? -(geometry.size.height / 4) : 0
            ZStack {
                // 弹窗内容
                VStack(spacing: 8) {
                    // 标题+图标一行
                    HStack(spacing: 4) {
                        Image("eye")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 50, height: 50)
                            .foregroundColor(customPink)
                        Text("添加新美瞳")
                            .font(.title3)
                            .fontWeight(.bold)
                            .foregroundColor(customPink)
                    }
                    .padding(.top, 8)
                    
                    // 美瞳名称输入
                    VStack(alignment: .leading, spacing: 6) {
                        Text("美瞳名称")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(customPink.opacity(0.8))
                            .padding(.top, -15)
                        
                        TextField("请输入美瞳名称", text: $lensName)
                            .focused($isNameFieldFocused)
                            .textFieldStyle(.plain)
                            .font(.system(size: 14))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(Color.gray.opacity(0.1))
                            .cornerRadius(6)
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(isNameFieldFocused ? customPink.opacity(0.6) : Color.clear, lineWidth: 1)
                            )
                    }
                    .padding(.horizontal, 12)
                    // 添加图片行
                    HStack {
                        Text("添加图片")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(customPink.opacity(0.8))
                        Spacer()
                        Button(action: {
                            // 弹出操作表，选择拍照或相册
                            showUsePhotoSheet = true
                        }) {
                            if let img = capturedImage {
                                HStack(spacing: 4) {
                                    Image(uiImage: img)
                                        .resizable()
                                        .aspectRatio(contentMode: .fill)
                                        .frame(width: 28, height: 28)
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.green, lineWidth: 2))
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.green)
                                        .font(.system(size: 18))
                                }
                            } else {
                                Image(systemName: "camera")
                                    .font(.system(size: 20))
                                    .foregroundColor(customPink)
                            }
                        }
                        .padding(.trailing, 8)
                    }
                    .padding(.horizontal, 12)
                    
                    // 美瞳类型选择 - 改为水平排列
                    VStack(alignment: .leading, spacing: 6) {
                        Text("美瞳类型")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(customPink.opacity(0.8))
                            .padding(.horizontal, 12)
                        
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(LensType.allCases, id: \.self) { type in
                                    Button(action: {
                                        selectedType = type
                                    }) {
                                        Text(type.rawValue)
                                            .font(.system(size: 11))
                                            .fontWeight(.medium)
                                            .foregroundColor(selectedType == type ? .white : customPink.opacity(0.7))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(selectedType == type ? customPink : customPink.opacity(0.1))
                                            .cornerRadius(12)
                                    }
                                }
                            }
                            .padding(.horizontal, 12)
                        }
                    }
                    
                    // 是否开始使用选择 - 放在同一行并缩小
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("是否开始使用")
                                .font(.caption)
                                .fontWeight(.medium)
                                .foregroundColor(customPink.opacity(0.8))
                            
                            Spacer()
                            
                            // 统一的开关样式 - 类似Toggle的外观
                            ZStack {
                                // 背景容器
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.gray.opacity(0.1))
                                    .frame(width: 80, height: 24)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(customPink.opacity(0.3), lineWidth: 1)
                                    )
                                
                                // 滑动指示器
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(customPink)
                                    .frame(width: 40, height: 24)
                                    .offset(x: startUsingNow ? 20 : -20)
                                    .animation(.easeInOut(duration: 0.2), value: startUsingNow)
                                
                                // 点击区域和文字
                                HStack(spacing: 0) {
                                    Button(action: {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            startUsingNow = false
                                            enableCareFluidReminder = false
                                            careFluidItem = nil
                                        }
                                    }) {
                                        Text("否")
                                            .font(.system(size: 12))
                                            .fontWeight(.medium)
                                            .foregroundColor(startUsingNow ? customPink.opacity(0.6) : .white)
                                            .frame(width: 40, height: 24)
                                            .background(Color.clear)
                                    }
                                    
                                    Button(action: {
                                        withAnimation(.easeInOut(duration: 0.2)) {
                                            startUsingNow = true
                                        }
                                    }) {
                                        Text("是")
                                            .font(.system(size: 12))
                                            .fontWeight(.medium)
                                            .foregroundColor(startUsingNow ? .white : customPink.opacity(0.6))
                                            .frame(width: 40, height: 24)
                                            .background(Color.clear)
                                    }
                                }
                            }
                            .zIndex(1) // 确保按钮在最上层
                        }
                        .padding(.horizontal, 12)
                        
                        // 护理液提醒选项（只在开始使用时显示）
                        if startUsingNow {
                            HStack {
                                Text("是否添加护理液更换提醒")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundColor(customPink.opacity(0.8))
                                
                                Spacer()
                                
                                // 统一的开关样式
                                ZStack {
                                    // 背景容器
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(Color.gray.opacity(0.1))
                                        .frame(width: 80, height: 24)
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 12)
                                                .stroke(customPink.opacity(0.3), lineWidth: 1)
                                        )
                                    
                                    // 滑动指示器
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(customPink)
                                        .frame(width: 40, height: 24)
                                        .offset(x: enableCareFluidReminder ? 20 : -20)
                                        .animation(.easeInOut(duration: 0.2), value: enableCareFluidReminder)
                                    
                                    // 点击区域和文字
                                    HStack(spacing: 0) {
                                        Button(action: {
                                            withAnimation(.easeInOut(duration: 0.2)) {
                                                enableCareFluidReminder = false
                                                careFluidItem = nil
                                            }
                                        }) {
                                            Text("否")
                                                .font(.system(size: 12))
                                                .fontWeight(.medium)
                                                .foregroundColor(enableCareFluidReminder ? customPink.opacity(0.6) : .white)
                                                .frame(width: 40, height: 24)
                                                .background(Color.clear)
                                        }
                                        
                                        Button(action: {
                                            withAnimation(.easeInOut(duration: 0.2)) {
                                                enableCareFluidReminder = true
                                                showingCareFluidSettings = true
                                            }
                                        }) {
                                            Text("是")
                                                .font(.system(size: 12))
                                                .fontWeight(.medium)
                                                .foregroundColor(enableCareFluidReminder ? .white : customPink.opacity(0.6))
                                                .frame(width: 40, height: 24)
                                                .background(Color.clear)
                                        }
                                    }
                                }
                                .zIndex(1)
                            }
                            .padding(.horizontal, 12)
                        }
                        
                        // 直接嵌入滚轮式日期选择器 - 缩小版本
                        if !startUsingNow {
                            // 囤货数量输入
                            HStack {
                                Text("囤货数量")
                                    .font(.system(size: 12))
                                    .foregroundColor(customPink.opacity(0.8))
                                Spacer()
                                TextField("数量", value: $stockCount, formatter: NumberFormatter())
                                    .keyboardType(.numberPad)
                                    .font(.system(size: 13))
                                    .frame(width: 40, height: 20)
                                    .multilineTextAlignment(.center)
                                    .background(Color.gray.opacity(0.1))
                                    .cornerRadius(6)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 6)
                                            .stroke(customPink.opacity(0.2), lineWidth: 1)
                                    )
                                    .focused($isStockCountFieldFocused)
                            }
                            .padding(.horizontal, 12)
                        }
                        // 直接嵌入滚轮式日期选择器 - 缩小版本
                        if startUsingNow {
                            VStack(spacing: 4) {
                                HStack {
                                    Text("开始时间")
                                        .font(.system(size: 11))
                                        .foregroundColor(customPink.opacity(0.8))
                                    Spacer()
                                }
                                .padding(.horizontal, 12)
                                
                                // 使用容器限制日期选择器的触摸区域
                                ZStack {
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(customPink.opacity(0.03))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 6)
                                                .stroke(customPink.opacity(0.1), lineWidth: 1)
                                        )
                                        .frame(height: 80)
                                    
                                    DatePicker("", selection: $customStartDate, displayedComponents: .date)
                                        .datePickerStyle(WheelDatePickerStyle())
                                        .labelsHidden()
                                        .scaleEffect(0.75) // 进一步缩小
                                        .frame(width: 250, height: 70) // 进一步缩小尺寸
                                        .clipped()
                                        .allowsHitTesting(true)
                                        .environment(\.locale, Locale(identifier: "zh_CN"))
                                        .onTapGesture {
                                            // 拦截点击事件
                                        }
                                }
                                .frame(height: 80)
                                .padding(.horizontal, 20) // 增加左右边距
                                .zIndex(0) // 确保在按钮下层
                            }
                            .padding(.top, 8) // 增加与按钮的间距
                        }
                    }
                    
                    // 按钮组
                    HStack(spacing: 8) {
                        Button(action: { onDismiss() }) {
                            Text("取消")
                                .font(.system(size: 14))
                                .fontWeight(.medium)
                                .foregroundColor(customPink.opacity(0.7))
                                .frame(maxWidth: .infinity)
                                .frame(height: 36)
                                .background(customPink.opacity(0.1))
                                .cornerRadius(6)
                        }
                        
                        Button(action: addOrUpdateLens) {
                            Text(lensToEdit == nil ? "添加" : "更新")
                                .font(.system(size: 14))
                                .fontWeight(.medium)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 36)
                                .background(lensName.isEmpty ? customPink.opacity(0.4) : customPink.opacity(0.8))
                                .cornerRadius(6)
                        }
                        .disabled(lensName.isEmpty)
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                    .zIndex(1) // 确保按钮在最上层
                    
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
                    y: geometry.size.height / 2 + keyboardOffset + liftOffset
                )
                .allowsHitTesting(true) // 确保弹窗内容可以接收点击
                .animation(.easeInOut(duration: 0.3), value: keyboardHeight)
                .animation(.easeInOut(duration: 0.2), value: startUsingNow)
                .animation(.easeInOut(duration: 0.2), value: shouldLiftForKeyboard)
                if showingSuccess {
                    VStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 32))
                            .foregroundColor(deepPink)
                        Text("添加成功！")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .foregroundColor(deepPink)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color.white)
                    .cornerRadius(10)
                    .shadow(color: deepPink.opacity(0.2), radius: 8, x: 0, y: 4)
                    .frame(width: popupWidth * 0.8)
                    .position(x: geometry.size.width / 2, y: geometry.size.height / 2 + keyboardOffset + liftOffset)
                    .allowsHitTesting(false)
                }
                // 中间弹窗方式弹出CareFluidView
                if showingCareFluidSettings {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()
                        .onTapGesture {
                            showingCareFluidSettings = false
                        }
                    CareFluidView(
                        lensManager: lensManager,
                        careFluidToEdit: careFluidItem ?? CareFluidItem(frequency: 4),
                        onDismiss: { newCareFluid in
                            careFluidItem = newCareFluid
                            showingCareFluidSettings = false
                        }
                    )
                    .transition(.scale.combined(with: .opacity))
                    .zIndex(100)
                }
            }
        }
        .onAppear {
            // 编辑模式下自动填充参数
            if let lens = lensToEdit {
                lensName = lens.name
                selectedType = lens.type
                startUsingNow = !lens.isInStock
                customStartDate = lens.startDate
                // 编辑模式下 stockCount 设为 1
                //（如需支持编辑囤货数量，可在此处补充逻辑）
            }
            // 监听键盘事件
            startKeyboardMonitoring()
        }
        .onTapGesture {
            // 点击弹窗外部时收起键盘
            isNameFieldFocused = false
            isStockCountFieldFocused = false
            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        }
        .onDisappear {
            stopKeyboardMonitoring()
        }
        // 拍照界面
        .fullScreenCover(isPresented: $showCamera) {
            CameraView(image: $capturedImage, isPresented: $showCamera, onUsePhoto: {})
        }
        .sheet(isPresented: $showImagePicker) {
            ImagePicker(image: $capturedImage)
        }
        .actionSheet(isPresented: $showUsePhotoSheet) {
            ActionSheet(title: Text("添加图片"), message: nil, buttons: [
                .default(Text("拍照")) {
                    // 检查相机权限
                    switch AVCaptureDevice.authorizationStatus(for: .video) {
                    case .authorized:
                        showCamera = true
                    case .notDetermined:
                        AVCaptureDevice.requestAccess(for: .video) { granted in
                            DispatchQueue.main.async {
                                if granted {
                                    showCamera = true
                                } else {
                                    showPermissionAlert(title: "无法访问相机", message: "请在设置中允许美瞳提醒助手访问相机。")
                                }
                            }
                        }
                    case .denied, .restricted:
                        showPermissionAlert(title: "无法访问相机", message: "请在设置中允许美瞳提醒助手访问相机。")
                    @unknown default:
                        showPermissionAlert(title: "无法访问相机", message: "请在设置中允许美瞳提醒助手访问相机。")
                    }
                },
                .default(Text("从相册选择")) {
                    // 检查相册权限
                    switch PHPhotoLibrary.authorizationStatus() {
                    case .authorized, .limited:
                        showImagePicker = true
                    case .notDetermined:
                        PHPhotoLibrary.requestAuthorization { status in
                            DispatchQueue.main.async {
                                if status == .authorized || status == .limited {
                                    showImagePicker = true
                                } else {
                                    showPermissionAlert(title: "无法访问相册", message: "请在设置中允许美瞳提醒助手访问相册。")
                                }
                            }
                        }
                    case .denied, .restricted:
                        showPermissionAlert(title: "无法访问相册", message: "请在设置中允许美瞳提醒助手访问相册。")
                    @unknown default:
                        showPermissionAlert(title: "无法访问相册", message: "请在设置中允许美瞳提醒助手访问相册。")
                    }
                },
                .cancel()
            ])
        }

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
    
    private func showPermissionAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "确定", style: .default))
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootVC = windowScene.windows.first?.rootViewController {
            rootVC.present(alert, animated: true)
        }
    }
    
    private func addOrUpdateLens() {
        guard !lensName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        let trimmedName = lensName.trimmingCharacters(in: .whitespacesAndNewlines)
        let imageData = capturedImage?.jpegData(compressionQuality: 0.9)
        
        // 创建护理液提醒（如果启用）
        let careFluidReminder = enableCareFluidReminder ? careFluidItem : nil
        
        if let old = lensToEdit {
            // 编辑模式，更新原对象
            let updated = LensItem(
                id: old.id,
                name: trimmedName,
                type: selectedType,
                createdDate: old.createdDate,
                startDate: startUsingNow ? customStartDate : Date(),
                expiryDate: old.expiryDate, // 这里可根据 type/startDate 重新计算
                isInStock: !startUsingNow,
                isReplaced: old.isReplaced,
                imageData: imageData ?? old.imageData,
                careFluidReminder: careFluidReminder
            )
            lensManager.updateLens(updated)
        } else {
            // 新增
            if startUsingNow {
                let newLens = LensItem(name: trimmedName, type: selectedType, startDate: customStartDate, isInStock: false, imageData: imageData, careFluidReminder: careFluidReminder)
                lensManager.addLens(newLens)
            } else {
                // 批量添加囤货
                let count = max(1, stockCount)
                for _ in 0..<count {
                    let newLens = LensItem(name: trimmedName, type: selectedType, startDate: Date(), isInStock: true, imageData: imageData, careFluidReminder: careFluidReminder)
                    lensManager.addLens(newLens)
                }
            }
        }
        // 显示成功提示
        showingSuccess = true
        // 1.5秒后自动关闭
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            onDismiss()
        }
    }
}

// 扩展用于自定义圆角
extension View {
    func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View {
        clipShape(RoundedCorner(radius: radius, corners: corners))
    }
}

struct RoundedCorner: Shape {
    var radius: CGFloat = .infinity
    var corners: UIRectCorner = .allCorners

    func path(in rect: CGRect) -> Path {
        let path = UIBezierPath(roundedRect: rect, byRoundingCorners: corners, cornerRadii: CGSize(width: radius, height: radius))
        return Path(path.cgPath)
    }
}

#Preview {
    ZStack {
        Color(red: 219/255, green: 105/255, blue: 147/255).opacity(0.1)
            .ignoresSafeArea()
        
        AddLensView(lensManager: LensManager.shared, onDismiss: {})
    }
} 
