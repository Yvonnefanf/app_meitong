import SwiftUI
import Combine
import AVFoundation
import Photos

struct LensEditView: View {
    @ObservedObject var lensManager: LensManager
    let lens: LensItem
    let onDismiss: () -> Void
    
    @State private var currentTab: EditTab = .lens
    @State private var showingSuccess = false
    
    // 美瞳编辑相关状态
    @State private var lensName: String = ""
    @State private var selectedType: LensType = .daily
    @State private var startUsingNow: Bool = true
    @State private var customStartDate: Date = Date()
    @State private var stockCount: Int = 1
    @State private var capturedImage: UIImage? = nil
    @State private var showImagePicker = false
    @State private var showCamera = false
    @State private var showUsePhotoSheet = false
    
    // 护理液编辑相关状态
    @State private var frequency: Int = 4
    @State private var changeStartDate: Date = Date()
    
    // 自定义粉色
    private let customPink = Color(red: 219/255, green: 105/255, blue: 147/255)
    private let deepPink = Color(red: 180/255, green: 80/255, blue: 120/255)
    
    enum EditTab {
        case lens
        case careFluid
    }
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // 背景遮罩
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                    .onTapGesture {
                        onDismiss()
                    }
                
                VStack(spacing: 0) {
                    // 顶部指示器
                    HStack(spacing: 0) {
                        // 美瞳编辑标签
                        Button(action: {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                currentTab = .lens
                            }
                        }) {
                            VStack(spacing: 4) {
                                Image("eye")
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 24, height: 24)
                                    .foregroundColor(currentTab == .lens ? customPink : .gray)
                                Text("美瞳")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundColor(currentTab == .lens ? customPink : .gray)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(currentTab == .lens ? customPink.opacity(0.1) : Color.clear)
                            .cornerRadius(8)
                        }
                        
                        // 护理液编辑标签（只在有护理液数据时显示）
                        if lens.careFluidReminder != nil {
                            Button(action: {
                                withAnimation(.easeInOut(duration: 0.3)) {
                                    currentTab = .careFluid
                                }
                            }) {
                                VStack(spacing: 4) {
                                    Image("water")
                                        .resizable()
                                        .aspectRatio(contentMode: .fit)
                                        .frame(width: 24, height: 24)
                                        .foregroundColor(currentTab == .careFluid ? customPink : .gray)
                                    Text("护理液")
                                        .font(.caption)
                                        .fontWeight(.medium)
                                        .foregroundColor(currentTab == .careFluid ? customPink : .gray)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(currentTab == .careFluid ? customPink.opacity(0.1) : Color.clear)
                                .cornerRadius(8)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    
                    // 滑动指示器
                    if lens.careFluidReminder != nil {
                        HStack(spacing: 0) {
                            Rectangle()
                                .fill(currentTab == .lens ? customPink : Color.gray.opacity(0.3))
                                .frame(height: 2)
                                .frame(maxWidth: .infinity)
                            
                            Rectangle()
                                .fill(currentTab == .careFluid ? customPink : Color.gray.opacity(0.3))
                                .frame(height: 2)
                                .frame(maxWidth: .infinity)
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        

                    }
                    
                    // 内容区域
                    if currentTab == .lens {
                        LensEditContent(
                            lens: lens,
                            lensName: $lensName,
                            selectedType: $selectedType,
                            startUsingNow: $startUsingNow,
                            customStartDate: $customStartDate,
                            stockCount: $stockCount,
                            capturedImage: $capturedImage,
                            showImagePicker: $showImagePicker,
                            showCamera: $showCamera,
                            showUsePhotoSheet: $showUsePhotoSheet,
                            onSave: saveLens,
                            onDismiss: onDismiss
                        )
                        .transition(.asymmetric(
                            insertion: .move(edge: .leading),
                            removal: .move(edge: .trailing)
                        ))
                    } else if let careFluid = lens.careFluidReminder {
                        CareFluidEditContent(
                            careFluid: careFluid,
                            frequency: $frequency,
                            changeStartDate: $changeStartDate,
                            onSave: saveCareFluid,
                            onDismiss: onDismiss
                        )
                        .transition(.asymmetric(
                            insertion: .move(edge: .trailing),
                            removal: .move(edge: .leading)
                        ))
                    }
                }
                .background(Color.white)
                .cornerRadius(16)
                .shadow(color: customPink.opacity(0.2), radius: 20, x: 0, y: 10)
                .padding(20)
                .frame(maxWidth: 400)
                .frame(maxHeight: 600)
                .position(
                    x: geometry.size.width / 2,
                    y: geometry.size.height / 2
                )
                .gesture(
                    DragGesture()
                        .onEnded { value in
                            if lens.careFluidReminder != nil {
                                let threshold: CGFloat = 50
                                let translationX = value.translation.width
                                if translationX > threshold && currentTab == .careFluid {
                                    withAnimation(.easeInOut(duration: 0.3)) {
                                        currentTab = .lens
                                    }
                                } else if translationX < -threshold && currentTab == .lens {
                                    withAnimation(.easeInOut(duration: 0.3)) {
                                        currentTab = .careFluid
                                    }
                                }
                            }
                        }
                )
                
                // 成功提示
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
                    .position(
                        x: geometry.size.width / 2,
                        y: geometry.size.height / 2
                    )
                    .allowsHitTesting(false)
                }
            }
        }
        .onAppear {
            initializeFormData()
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraView(image: $capturedImage, isPresented: $showCamera, onUsePhoto: {})
        }
        .sheet(isPresented: $showImagePicker) {
            ImagePicker(image: $capturedImage)
        }
        .actionSheet(isPresented: $showUsePhotoSheet) {
            ActionSheet(title: Text("选择图片"), message: nil, buttons: [
                .default(Text("拍照")) {
                    checkCameraPermission()
                },
                .default(Text("从相册选择")) {
                    checkPhotoLibraryPermission()
                },
                .cancel()
            ])
        }
    }
    
    private func initializeFormData() {
        // 初始化美瞳编辑数据
        lensName = lens.name
        selectedType = lens.type
        startUsingNow = !lens.isInStock
        customStartDate = lens.startDate
        stockCount = lens.stockCount
        
        // 初始化护理液编辑数据
        if let careFluid = lens.careFluidReminder {
            frequency = careFluid.frequency
            changeStartDate = careFluid.changeStartDate
        }
        
        // 加载图片
        if let imageData = lens.imageData {
            capturedImage = UIImage(data: imageData)
        }
    }
    
    private func saveLens() {
        guard !lensName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        
        let trimmedName = lensName.trimmingCharacters(in: .whitespacesAndNewlines)
        let imageData = capturedImage?.jpegData(compressionQuality: 0.9)
        
        // 根据新的开始时间重新计算过期时间
        let newStartDate = startUsingNow ? customStartDate : Date()
        let newExpiryDate: Date
        
        // 强制重新计算过期时间（如果美瞳不是囤货状态）
        if !lens.isInStock {
            // 美瞳在使用中，必须重新计算过期时间
            let days = TimeSettings.shared.getDays(for: selectedType)
            let totalTimeInterval = days * 24 * 60 * 60
            newExpiryDate = newStartDate.addingTimeInterval(totalTimeInterval)
        } else {
            // 如果还是囤货状态，保持原来的过期时间
            newExpiryDate = lens.expiryDate
        }
        
        let updatedLens = LensItem(
            id: lens.id,
            name: trimmedName,
            type: selectedType,
            createdDate: lens.createdDate,
            startDate: newStartDate,
            expiryDate: newExpiryDate,
            isInStock: !startUsingNow,
            isReplaced: lens.isReplaced,
            imageData: imageData ?? lens.imageData,
            careFluidReminder: lens.careFluidReminder,
            stockCount: stockCount
        )
        
        lensManager.updateLens(updatedLens)
        
        // 编辑完成后立即检查过期状态
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            checkExpiredAfterEdit(updatedLens)
        }
        
        showSuccessMessage()
    }
    
    private func saveCareFluid() {
        guard let originalCareFluid = lens.careFluidReminder else { return }
        
        let updatedCareFluid = CareFluidItem(
            id: originalCareFluid.id,
            createdDate: originalCareFluid.createdDate,
            changeStartDate: changeStartDate,
            frequency: frequency,
            isProcessed: originalCareFluid.isProcessed
        )
        
        lensManager.updateCareFluid(updatedCareFluid)
        
        // 同时更新美瞳中的护理液提醒
        var updatedLens = lens
        updatedLens.careFluidReminder = updatedCareFluid
        lensManager.updateLens(updatedLens)
        
        showSuccessMessage()
    }
    
    private func showSuccessMessage() {
        showingSuccess = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            onDismiss()
        }
    }
    
    private func checkExpiredAfterEdit(_ updatedLens: LensItem) {
        // 检查编辑后的美瞳是否过期
        if updatedLens.isExpired && !updatedLens.isReplaced {
            NotificationManager.shared.showExpiredLensAlert(
                for: updatedLens,
                onReplace: {
                    lensManager.markAsReplaced(updatedLens)
                },
                onRemindLater: {
                    // 30分钟后再次检查
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1800) {
                        if lensManager.lenses.contains(where: { $0.id == updatedLens.id && $0.isExpired && !$0.isReplaced }) {
                            NotificationManager.shared.showExpiredLensAlert(
                                for: updatedLens,
                                onReplace: { lensManager.markAsReplaced(updatedLens) },
                                onRemindLater: { }
                            )
                        }
                    }
                }
            )
        } else {
            // 如果美瞳不再过期，确保UI更新
            // 强制触发LensManager的更新
            DispatchQueue.main.async {
                self.lensManager.objectWillChange.send()
            }
        }
    }
    
    private func checkCameraPermission() {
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
    }
    
    private func checkPhotoLibraryPermission() {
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
    }
    
    private func showPermissionAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "确定", style: .default))
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootVC = windowScene.windows.first?.rootViewController {
            rootVC.present(alert, animated: true)
        }
    }
}

// 美瞳编辑内容视图
struct LensEditContent: View {
    let lens: LensItem
    @Binding var lensName: String
    @Binding var selectedType: LensType
    @Binding var startUsingNow: Bool
    @Binding var customStartDate: Date
    @Binding var stockCount: Int
    @Binding var capturedImage: UIImage?
    @Binding var showImagePicker: Bool
    @Binding var showCamera: Bool
    @Binding var showUsePhotoSheet: Bool
    let onSave: () -> Void
    let onDismiss: () -> Void
    
    private let customPink = Color(red: 219/255, green: 105/255, blue: 147/255)
    
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // 美瞳名称
                VStack(alignment: .leading, spacing: 6) {
                    Text("美瞳名称")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(customPink.opacity(0.8))
                    
                    TextField("请输入美瞳名称", text: $lensName)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(6)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(customPink.opacity(0.3), lineWidth: 1)
                        )
                }
                .padding(.horizontal, 16)
                
                // 图片选择
                HStack {
                    Text("美瞳图片")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(customPink.opacity(0.8))
                    
                    Spacer()
                    
                    Button(action: { showUsePhotoSheet = true }) {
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
                }
                .padding(.horizontal, 16)
                
                // 美瞳类型选择
                VStack(alignment: .leading, spacing: 6) {
                    Text("美瞳类型")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(customPink.opacity(0.8))
                        .padding(.horizontal, 16)
                    
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(LensType.allCases, id: \.self) { type in
                                Button(action: { selectedType = type }) {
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
                        .padding(.horizontal, 16)
                    }
                }
                
                // 使用状态选择
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("使用状态")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(customPink.opacity(0.8))
                        
                        Spacer()
                        
                        // 开关样式
                        ZStack {
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color.gray.opacity(0.1))
                                .frame(width: 80, height: 24)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12)
                                        .stroke(customPink.opacity(0.3), lineWidth: 1)
                                )
                            
                            RoundedRectangle(cornerRadius: 12)
                                .fill(customPink)
                                .frame(width: 40, height: 24)
                                .offset(x: startUsingNow ? 20 : -20)
                                .animation(.easeInOut(duration: 0.2), value: startUsingNow)
                            
                            HStack(spacing: 0) {
                                Button(action: {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        startUsingNow = false
                                    }
                                }) {
                                    Text("囤货")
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
                                    Text("使用中")
                                        .font(.system(size: 12))
                                        .fontWeight(.medium)
                                        .foregroundColor(startUsingNow ? .white : customPink.opacity(0.6))
                                        .frame(width: 40, height: 24)
                                        .background(Color.clear)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    
                    // 囤货数量或开始时间
                    if !startUsingNow {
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
                        }
                        .padding(.horizontal, 16)
                    } else {
                        VStack(spacing: 4) {
                            HStack {
                                Text("开始时间")
                                    .font(.system(size: 11))
                                    .foregroundColor(customPink.opacity(0.8))
                                Spacer()
                            }
                            .padding(.horizontal, 16)
                            
                            DatePicker("", selection: $customStartDate, displayedComponents: .date)
                                .datePickerStyle(WheelDatePickerStyle())
                                .labelsHidden()
                                .scaleEffect(0.8)
                                .frame(height: 100)
                                .environment(\.locale, Locale(identifier: "zh_CN"))
                                .padding(.horizontal, 16)
                        }
                    }
                }
                
                // 按钮组
                HStack(spacing: 8) {
                    Button(action: onDismiss) {
                        Text("取消")
                            .font(.system(size: 14))
                            .fontWeight(.medium)
                            .foregroundColor(customPink.opacity(0.7))
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(customPink.opacity(0.1))
                            .cornerRadius(6)
                    }
                    
                    Button(action: onSave) {
                        Text("保存")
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
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
        }
    }
}

// 护理液编辑内容视图
struct CareFluidEditContent: View {
    let careFluid: CareFluidItem
    @Binding var frequency: Int
    @Binding var changeStartDate: Date
    let onSave: () -> Void
    let onDismiss: () -> Void
    
    private let customPink = Color(red: 219/255, green: 105/255, blue: 147/255)
    
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // 护理液图标
                Image("water")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 60, height: 50)
                    .foregroundColor(customPink)
                    .padding(.top, 8)
                
                // 更换频率设置
                VStack(alignment: .leading, spacing: 8) {
                    Text("更换频率（天）")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(customPink.opacity(0.8))
                        .padding(.horizontal, 16)
                    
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
                
                // 最新更换时间设置
                VStack(alignment: .leading, spacing: 8) {
                    Text("最新更换时间")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(customPink.opacity(0.8))
                        .padding(.horizontal, 16)
                    
                    DatePicker("", selection: $changeStartDate, displayedComponents: .date)
                        .datePickerStyle(WheelDatePickerStyle())
                        .labelsHidden()
                        .scaleEffect(0.8)
                        .frame(height: 100)
                        .environment(\.locale, Locale(identifier: "zh_CN"))
                        .padding(.horizontal, 16)
                }
                
                // 按钮组
                HStack(spacing: 8) {
                    Button(action: onDismiss) {
                        Text("取消")
                            .font(.system(size: 14))
                            .fontWeight(.medium)
                            .foregroundColor(customPink.opacity(0.7))
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(customPink.opacity(0.1))
                            .cornerRadius(6)
                    }
                    
                    Button(action: onSave) {
                        Text("保存")
                            .font(.system(size: 14))
                            .fontWeight(.medium)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(customPink.opacity(0.8))
                            .cornerRadius(6)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
        }
    }
}

#Preview {
    ZStack {
        Color(red: 219/255, green: 105/255, blue: 147/255).opacity(0.1)
            .ignoresSafeArea()
        
        LensEditView(
            lensManager: LensManager.shared,
            lens: LensItem(
                name: "测试美瞳",
                type: .monthly,
                careFluidReminder: CareFluidItem(frequency: 4)
            ),
            onDismiss: {}
        )
    }
} 
