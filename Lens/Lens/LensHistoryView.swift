import SwiftUI
import AVFoundation
import Photos

// 囤货分组结构
struct StockGroup {
    let name: String
    let type: LensType
    let lenses: [LensItem]
    let sample: LensItem
}

struct LensHistoryView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var lensManager: LensManager
    @State private var editingLens: LensItem? = nil
    @State private var selectedTab: Int = 0 // 0:美瞳 1:囤货 2:历史记录
    @State private var showingStockCareFluidSettings = false
    @State private var stockCareFluidItem: CareFluidItem? = nil
    @State private var currentStockLens: LensItem? = nil
    @State private var renderToken = UUID()
    
    // 自定义粉色
    private let customPink: Color = {
        let r = 219.0 / 255.0
        let g = 105.0 / 255.0
        let b = 147.0 / 255.0
        return Color(red: r, green: g, blue: b)
    }()
    
    // 蓝色用于护理液进度条
    private let careFluidBlue = Color(red: 135/255, green: 206/255, blue: 235/255)
    
    // 囤货分组数据
    private var groupedStockLenses: [StockGroup] {
        let stockLenses = lensManager.lenses.filter { $0.isInStock }
        var groupedDict: [String: [LensItem]] = [:]
        
        // 分组
        for lens in stockLenses {
            let key = "\(lens.name)_\(lens.type.rawValue)"
            if groupedDict[key] == nil {
                groupedDict[key] = []
            }
            groupedDict[key]?.append(lens)
        }
        
        // 转换为StockGroup
        var result: [StockGroup] = []
        for (key, lenses) in groupedDict {
            let components = key.split(separator: "_", maxSplits: 1)
            if components.count < 2 { continue }
            
            let name = String(components[0])
            let typeRawValue = String(components[1])
            guard let type = LensType(rawValue: typeRawValue) else { continue }
            guard let firstLens = lenses.first else { continue }
            
            let group = StockGroup(
                name: name,
                type: type,
                lenses: lenses,
                sample: firstLens
            )
            result.append(group)
        }
        
        // 排序
        result.sort { $0.sample.createdDate > $1.sample.createdDate }
        return result
    }
    
    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                // 分类 Tab
                HStack(spacing: 0) {
                    // 美瞳 Tab
                    let isActiveTab0 = selectedTab == 0
                    Button(action: { selectedTab = 0; renderToken = UUID(); lensManager.objectWillChange.send() }) {
                        Text("美瞳")
                            .font(.system(size: 15, weight: isActiveTab0 ? .bold : .regular))
                            .foregroundColor(isActiveTab0 ? customPink : .gray)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity)
                            .background(isActiveTab0 ? customPink.opacity(0.08) : Color.clear)
                    }
                    
                    // 囤货 Tab
                    let isActiveTab1 = selectedTab == 1
                    Button(action: { selectedTab = 1; renderToken = UUID(); lensManager.objectWillChange.send() }) {
                        Text("囤货")
                            .font(.system(size: 15, weight: isActiveTab1 ? .bold : .regular))
                            .foregroundColor(isActiveTab1 ? customPink : .gray)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity)
                            .background(isActiveTab1 ? customPink.opacity(0.08) : Color.clear)
                    }
                    
                    // 历史记录 Tab
                    let isActiveTab2 = selectedTab == 2
                    Button(action: { selectedTab = 2; renderToken = UUID(); lensManager.objectWillChange.send() }) {
                        Text("历史记录")
                            .font(.system(size: 15, weight: isActiveTab2 ? .bold : .regular))
                            .foregroundColor(isActiveTab2 ? customPink : .gray)
                            .padding(.vertical, 10)
                            .frame(maxWidth: .infinity)
                            .background(isActiveTab2 ? customPink.opacity(0.08) : Color.clear)
                    }
                }
                .background(Color.white)
                .frame(height: 44)
                Divider()
                ScrollView {
                    if lensManager.lenses.isEmpty {
                        VStack(spacing: 20) {
                            Image(systemName: "eye.slash")
                                .font(.system(size: 60))
                                .foregroundColor(customPink.opacity(0.6))
                                .padding(.top, 50)
                            Text("还没有记录")
                                .font(.title2)
                                .fontWeight(.medium)
                                .foregroundColor(customPink.opacity(0.8))
                            Text("添加您的第一副美瞳开始管理")
                                .font(.subheadline)
                                .foregroundColor(customPink.opacity(0.6))
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .background(Color.white)
                    } else {
                        LazyVStack(spacing: 12) {
                            if selectedTab == 0 {
                                // 美瞳（只显示使用中的，不包括囤货和已更换的）
                                let activeLenses = lensManager.lenses.filter { !$0.isInStock && !$0.isReplaced }
                                let sortedLenses = activeLenses.sorted(by: { $0.createdDate > $1.createdDate })
                                ForEach(sortedLenses) { lens in
                                    let lensContent = LensItemWithCareFluidView(
                                        lens: lens,
                                        customPink: customPink,
                                        careFluidBlue: careFluidBlue,
                                        onDelete: {
                                            if lens.isReplaced {
                                                lensManager.deleteLens(lens)
                                            } else {
                                                lensManager.markAsReplaced(lens)
                                            }
                                        },
                                        onStartUsing: { startDate in
                                            lensManager.startUsing(lens, startDate: startDate)
                                        },
                                        onResetCareFluid: {
                                            if let careFluid = lens.careFluidReminder {
                                                lensManager.resetLensCareFluidReminder(lens)
                                            }
                                        }
                                    )
                                    
                                    SwipeableCardView(
                                        content: { lensContent },
                                        onDelete: {
                                            if lens.isReplaced {
                                                lensManager.deleteLens(lens)
                                            } else {
                                                lensManager.markAsReplaced(lens)
                                            }
                                        },
                                        onEdit: {
                                            editingLens = lens
                                        },
                                        lens: lens,
                                        lensManager: lensManager,
                                        isHistoryView: false
                                    )
                                }
                            } else if selectedTab == 1 {
                                // 囤货 - 按名称和类型分组显示
                                ForEach(groupedStockLenses, id: \.name) { group in
                                    let stockContent = StockLensItemView(
                                        lens: group.sample,
                                        customPink: customPink,
                                        onUseOne: {
                                            // 使用一个囤货的逻辑（不添加护理液提醒）
                                            lensManager.useOneFromStock(group.sample)
                                        },
                                        totalStockCount: group.lenses.count,
                                        onShowCareFluidSettings: { lens in
                                            currentStockLens = lens
                                            showingStockCareFluidSettings = true
                                        }
                                    )
                                    
                                    SwipeableCardView(
                                        content: { stockContent },
                                        onDelete: {
                                            // 删除整个囤货组
                                            for lens in group.lenses {
                                                lensManager.deleteLens(lens)
                                            }
                                        },
                                        onEdit: {
                                            editingLens = group.sample
                                        },
                                        lens: group.sample,
                                        lensManager: lensManager,
                                        isHistoryView: false
                                    )
                                }
                            } else if selectedTab == 2 {
                                // 历史记录 - 只显示已更换的美瞳
                                let replacedLenses = lensManager.lenses.filter { $0.isReplaced }
                                let sortedReplacedLenses = replacedLenses.sorted(by: { $0.createdDate > $1.createdDate })
                                
                                if sortedReplacedLenses.isEmpty {
                                    VStack(spacing: 20) {
                                        Image(systemName: "clock.arrow.circlepath")
                                            .font(.system(size: 60))
                                            .foregroundColor(customPink.opacity(0.6))
                                            .padding(.top, 50)
                                        Text("暂无历史记录")
                                            .font(.title2)
                                            .fontWeight(.medium)
                                            .foregroundColor(customPink.opacity(0.8))
                                        Text("已更换的美瞳会显示在这里")
                                            .font(.subheadline)
                                            .foregroundColor(customPink.opacity(0.6))
                                            .multilineTextAlignment(.center)
                                    }
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    .background(Color.white)
                                } else {
                                    ForEach(sortedReplacedLenses) { lens in
                                        let historyContent = HistoryLensItemView(
                                            lens: lens,
                                            customPink: customPink,
                                            careFluidBlue: careFluidBlue,
                                            onDelete: {
                                                lensManager.deleteLens(lens)
                                            }
                                        )
                                        
                                        SwipeableCardView(
                                            content: { historyContent },
                                            onDelete: {
                                                lensManager.deleteLens(lens)
                                            },
                                            onEdit: {
                                                editingLens = lens
                                            },
                                            onRestore: {
                                                lensManager.restoreLens(lens)
                                            },
                                            lens: lens,
                                            lensManager: lensManager,
                                            isHistoryView: true
                                        )
                                    }
                                }
                            }
                        }
                        .padding()
                        .id(renderToken)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.white)
                .navigationTitle("记录")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("完成") {
                            // 强制刷新一次（与切换同逻辑）
                            renderToken = UUID()
                            lensManager.objectWillChange.send()
                            dismiss()
                        }
                        .foregroundColor(customPink)
                    }
                }
            }
                    .accentColor(customPink)
        .onAppear {
            // 进入记录页面时重新加载数据
            lensManager.reloadCareFluidItems()
        }
        // 编辑美瞳弹窗
        .sheet(item: $editingLens) { lens in
            AddLensView(lensManager: lensManager, lensToEdit: lens) {
                editingLens = nil
            }
        }
        // 囤货护理液弹窗
        .overlay(
            Group {
                if showingStockCareFluidSettings {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()
                        .onTapGesture {
                            showingStockCareFluidSettings = false
                        }
                    CareFluidView(
                        lensManager: lensManager,
                        careFluidToEdit: stockCareFluidItem ?? CareFluidItem(frequency: 4),
                        onDismiss: { newCareFluid in
                            stockCareFluidItem = newCareFluid
                            showingStockCareFluidSettings = false
                            // 保存护理液设置后开始使用囤货
                            if let stockLens = currentStockLens {
                                // 先创建护理液提醒
                                let careFluidWithReminder = CareFluidItem(
                                    frequency: newCareFluid.frequency,
                                    changeStartDate: newCareFluid.changeStartDate
                                )
                                
                                // 使用囤货并传递护理液提醒
                                lensManager.useOneFromStockWithCareFluid(stockLens, careFluid: careFluidWithReminder)
                                currentStockLens = nil
                            }
                        }
                    )
                    .transition(.scale.combined(with: .opacity))
                    .zIndex(100)
                }
            }
        )
        }
    }
    
    // 图片查看弹窗
    private struct LensImageSheetView: View {
        let lens: LensItem
        let customPink: Color
        @Binding var showImageSheet: Bool
        @Binding var showImagePicker: Bool
        @Binding var tempImage: UIImage?
        let lensManager: LensManager
        
        @State private var showUsePhotoSheet = false
        @State private var showCamera = false
        
        var body: some View {
            VStack(spacing: 16) {
                if let data = lens.imageData, let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: 240, maxHeight: 240)
                        .cornerRadius(12)
                    Button("更换图片") { 
                        print("LensImageSheetView: 更换图片按钮被点击")
                        showUsePhotoSheet = true 
                    }
                        .font(.system(size: 15))
                        .padding(.vertical, 8)
                        .padding(.horizontal, 24)
                        .background(customPink.opacity(0.8))
                        .foregroundColor(.white)
                        .cornerRadius(8)
                } else {
                    Text("暂无图片")
                        .foregroundColor(.gray)
                        .padding(.top, 40)
                    Button("拍照/上传图片") { 
                        print("LensImageSheetView: 拍照/上传图片按钮被点击")
                        showUsePhotoSheet = true 
                    }
                        .font(.system(size: 15))
                        .padding(.vertical, 8)
                        .padding(.horizontal, 24)
                        .background(customPink.opacity(0.8))
                        .foregroundColor(.white)
                        .cornerRadius(8)
                }
                Button("关闭") { showImageSheet = false }
                    .padding(.top, 8)
            }
            .padding(32)
            .fullScreenCover(isPresented: $showCamera) {
                CameraView(image: $tempImage, isPresented: $showCamera, onUsePhoto: {})
            }
            .sheet(isPresented: $showImagePicker) {
                ImagePicker(image: $tempImage)
            }
            .actionSheet(isPresented: $showUsePhotoSheet) {
                ActionSheet(title: Text("选择图片"), message: nil, buttons: [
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
            .onChange(of: tempImage) { newImage in
                if let img = newImage {
                    print("LensImageSheetView: Image selected for \(lens.name)")
                    lensManager.updateLensImage(lens, image: img)
                    tempImage = nil
                }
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
    
    
    // #Preview {
    //     LensHistoryView(lensManager: LensManager())
    // }
    
    // 美瞳项目视图（包含护理液进度条）
    struct LensItemWithCareFluidView: View {
        let lens: LensItem
        let customPink: Color
        let careFluidBlue: Color
        let onDelete: () -> Void
        let onStartUsing: (Date) -> Void
        let onResetCareFluid: () -> Void
        
        @State private var showImageSheet = false
        @State private var showImagePicker = false
        @State private var tempImage: UIImage? = nil
        @EnvironmentObject var lensManager: LensManager
        
        // 状态颜色
        private var statusColor: Color {
            if lens.isInStock {
                return .blue
            } else if lens.isReplaced {
                return .green
            } else if lens.isExpired {
                return .red
            } else {
                let remaining = daysRemaining
                if remaining < 1 {
                    return .orange
                } else {
                    return customPink
                }
            }
        }
        
        // 计算剩余天数
        private var daysRemaining: Double {
            if lens.isReplaced || lens.isInStock {
                return 0
            }
            let timeInterval = lens.expiryDate.timeIntervalSinceNow
            return max(0, timeInterval / (24 * 60 * 60))
        }
        
        // 状态图标名称
        private var statusImageName: String {
            lens.isExpired ? "eye.slash.fill" : "eye.fill"
        }
        
        // 美瞳状态图标视图
        private var lensStatusIconView: some View {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(statusColor.opacity(0.2))
                    .frame(width: 36, height: 36)
                if let data = lens.imageData, let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 32, height: 32)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(statusColor, lineWidth: 2))
                } else if lens.isInStock {
                    Image(systemName: "archivebox.fill")
                        .font(.system(size: 16))
                        .foregroundColor(statusColor)
                } else if lens.isReplaced {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(statusColor)
                } else {
                    Image(systemName: statusImageName)
                        .font(.system(size: 16))
                        .foregroundColor(statusColor)
                }
            }
            .onTapGesture {
                showImageSheet = true
            }
        }
        
        var body: some View {
            VStack(alignment: .leading, spacing: 12) {
                // 美瞳基本信息
                HStack {
                    // 美瞳图片
                    lensStatusIconView
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(lens.name)
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundColor(lens.isReplaced ? .gray.opacity(0.7) : customPink)
                        
                        Text("类型: \(lens.type.displayName)")
                            .font(.caption)
                            .foregroundColor(lens.isReplaced ? .gray.opacity(0.5) : customPink.opacity(0.7))
                    }
                    
                    Spacer()
                    
                    // 按钮区域
                    HStack(spacing: 8) {
                        // 护理液重置按钮（只在有护理液提醒且未处理时显示）
                        if let careFluid = lens.careFluidReminder, !careFluid.isProcessed {
                            Button(action: onResetCareFluid) {
                                Image(systemName: "drop.fill")
                                    .font(.system(size: 14))
                                    .foregroundColor(careFluidBlue.opacity(0.8))
                                    .padding(8)
                                    .background(careFluidBlue.opacity(0.1))
                                    .clipShape(Circle())
                            }
                        }
                        
                        // 处理按钮
                        Button(action: onDelete) {
                            Image(systemName: lens.isReplaced ? "trash" : "checkmark")
                                .font(.system(size: 14))
                                .foregroundColor(customPink.opacity(0.6))
                                .padding(8)
                                .background(customPink.opacity(0.1))
                                .clipShape(Circle())
                        }
                    }
                }
                
                // 美瞳使用进度条
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("使用进度")
                            .font(.caption)
                            .foregroundColor(lens.isReplaced ? .gray.opacity(0.6) : customPink.opacity(0.8))
                        Spacer()
                        if lens.type == .daily && lens.type.days < 1 {
                            // 日抛按小时显示（默认0.33天 = 8小时）
                            let hoursUsed = Calendar.current.dateComponents([.hour], from: lens.startDate, to: Date()).hour ?? 0
                            let totalHours = Int(lens.type.days * 24)
                            Text("\(hoursUsed)/\(totalHours) 小时")
                                .font(.caption)
                                .foregroundColor(lens.isReplaced ? .gray.opacity(0.4) : customPink.opacity(0.6))
                        } else {
                            // 其他类型按天显示，或者自定义的日抛也按天显示
                            let daysUsed = Calendar.current.dateComponents([.day], from: lens.startDate, to: Date()).day ?? 0
                            let totalDays = Int(lens.type.days)
                            Text("\(daysUsed)/\(totalDays) 天")
                                .font(.caption)
                                .foregroundColor(lens.isReplaced ? .gray.opacity(0.4) : customPink.opacity(0.6))
                        }
                    }
                    
                    ProgressView(value: lens.usageProgress, total: 1.0)
                        .progressViewStyle(LinearProgressViewStyle(tint: lens.isReplaced ? Color.gray : customPink))
                        .frame(height: 8)
                        .background(Color.gray.opacity(0.2))
                        .cornerRadius(4)
                }
                
                // 护理液更换进度条（如果有护理液提醒）
                if let careFluid = lens.careFluidReminder {
                    let daysSinceChangeStart = Calendar.current.dateComponents([.day], from: careFluid.changeStartDate, to: Date()).day ?? 0
                    
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("护理液更换")
                                .font(.caption)
                                .foregroundColor(careFluid.isProcessed ? .gray.opacity(0.6) : careFluidBlue.opacity(0.8))
                            Spacer()
                            if daysSinceChangeStart >= careFluid.frequency {
                                Text("⚠️")
                                    .font(.caption)
                                    .fontWeight(.bold)
                            } else {
                                Text("\(daysSinceChangeStart)/\(careFluid.frequency) 天")
                                    .font(.caption)
                                    .foregroundColor(careFluid.isProcessed ? .gray.opacity(0.4) : careFluidBlue.opacity(0.6))
                            }
                        }
                        
                        ProgressView(value: careFluid.changeProgress, total: 1.0)
                            .progressViewStyle(LinearProgressViewStyle(tint: careFluid.isProcessed ? Color.gray : (daysSinceChangeStart >= careFluid.frequency ? Color.red : careFluidBlue)))
                            .frame(height: 8)
                            .background(Color.gray.opacity(0.2))
                            .cornerRadius(4)
                    }
                }
                
                // 状态信息
                HStack {
                    // 美瞳状态
                    if lens.isExpired && !lens.isReplaced {
                        Label("已过期", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundColor(.red)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.red.opacity(0.1))
                            .cornerRadius(8)
                    } else if !lens.isExpired && !lens.isReplaced {
                        Label("正常", systemImage: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundColor(.green)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.green.opacity(0.1))
                            .cornerRadius(8)
                    }
                    
                    // 护理液状态
                    if let careFluid = lens.careFluidReminder {
                        if careFluid.needsChange && !careFluid.isProcessed {
                            Label("护理液需更换", systemImage: "drop.fill")
                                .font(.caption)
                                .foregroundColor(.orange)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.orange.opacity(0.1))
                                .cornerRadius(8)
                        } else if !careFluid.needsChange && !careFluid.isProcessed {
                            Label("护理液正常", systemImage: "drop.fill")
                                .font(.caption)
                                .foregroundColor(careFluidBlue)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(careFluidBlue.opacity(0.1))
                                .cornerRadius(8)
                        }
                    }
                    
                    // 已处理状态
                    if lens.isReplaced {
                        Label("已更换", systemImage: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundColor(.gray)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.gray.opacity(0.1))
                            .cornerRadius(8)
                    }
                    
                    Spacer()
                }
            }
            .padding()
            .background(Color.white)
            .cornerRadius(12)
            .shadow(color: customPink.opacity(0.1), radius: 8, x: 0, y: 4)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(customPink.opacity(0.2), lineWidth: 1)
            )
            .opacity(lens.isReplaced ? 0.6 : 1.0)
            .sheet(isPresented: $showImageSheet) {
                LensImageSheetView(
                    lens: lens,
                    customPink: customPink,
                    showImageSheet: $showImageSheet,
                    showImagePicker: $showImagePicker,
                    tempImage: $tempImage,
                    lensManager: lensManager
                )
            }
        }
    }
    
    // 囤货美瞳项目视图
    struct StockLensItemView: View {
        let lens: LensItem
        let customPink: Color
        let onUseOne: () -> Void
        let totalStockCount: Int? // 可选的总数量，用于分组显示
        let onShowCareFluidSettings: (LensItem) -> Void // 新增：显示护理液设置的回调
        
        @State private var showingCareFluidAlert = false
        @State private var showImageSheet = false
        @State private var showImagePicker = false
        @State private var tempImage: UIImage? = nil
        @EnvironmentObject var lensManager: LensManager
        
        var body: some View {
            VStack(alignment: .leading, spacing: 12) {
                // 美瞳基本信息
                HStack {
                    // 美瞳图片
                    stockLensIconView
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(lens.name)
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundColor(customPink)
                        
                        Text("类型: \(lens.type.displayName)")
                            .font(.caption)
                            .foregroundColor(customPink.opacity(0.7))
                    }
                    
                    Spacer()
                    
                    // 使用按钮
                    Button(action: {
                        showingCareFluidAlert = true
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "archivebox.fill")
                                .font(.system(size: 14))
                            Text("使用")
                                .font(.system(size: 12))
                                .fontWeight(.medium)
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(customPink)
                        .cornerRadius(8)
                    }
                }
                
                // 囤货数量信息
                HStack {
                    Text("囤货数量")
                        .font(.caption)
                        .foregroundColor(customPink.opacity(0.8))
                    Spacer()
                    Text("\(totalStockCount ?? lens.stockCount)")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(customPink)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(customPink.opacity(0.1))
                        .cornerRadius(6)
                }
            }
            .padding()
            .background(Color.white)
            .cornerRadius(12)
            .shadow(color: customPink.opacity(0.1), radius: 8, x: 0, y: 4)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(customPink.opacity(0.2), lineWidth: 1)
            )
            .confirmationDialog("是否添加护理液提醒？", isPresented: $showingCareFluidAlert, titleVisibility: .visible) {
                Button("否", role: .destructive) {
                    // 直接开始使用，不添加护理液提醒
                    onUseOne()
                }
                Button("是") {
                    onShowCareFluidSettings(lens)
                }
            } message: {
                Text("开始使用这副美瞳时，是否需要设置护理液更换提醒？")
            }
            .sheet(isPresented: $showImageSheet) {
                LensImageSheetView(
                    lens: lens,
                    customPink: customPink,
                    showImageSheet: $showImageSheet,
                    showImagePicker: $showImagePicker,
                    tempImage: $tempImage,
                    lensManager: lensManager
                )
            }
        }
        
        // 囤货美瞳图标视图
        private var stockLensIconView: some View {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(customPink.opacity(0.2))
                    .frame(width: 36, height: 36)
                if let data = lens.imageData, let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 32, height: 32)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(customPink, lineWidth: 2))
                } else {
                    Image(systemName: "archivebox.fill")
                        .font(.system(size: 16))
                        .foregroundColor(customPink)
                }
            }
            .contentShape(Rectangle()) // 确保整个区域都可以点击
            .onTapGesture {
                showImageSheet = true
            }
        }
    }
    
    // 历史记录美瞳项目视图
    struct HistoryLensItemView: View {
        let lens: LensItem
        let customPink: Color
        let careFluidBlue: Color
        let onDelete: () -> Void
        
        @State private var showImageSheet = false
        @State private var showImagePicker = false
        @State private var tempImage: UIImage? = nil
        @EnvironmentObject var lensManager: LensManager
        
        // 历史记录美瞳图标视图
        private var historyLensIconView: some View {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.gray.opacity(0.2))
                    .frame(width: 36, height: 36)
                if let data = lens.imageData, let uiImage = UIImage(data: data) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 32, height: 32)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.gray, lineWidth: 2))
                } else {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(Color.gray)
                }
            }
            .onTapGesture {
                showImageSheet = true
            }
        }
        
        var body: some View {
            VStack(alignment: .leading, spacing: 12) {
                // 美瞳基本信息
                HStack {
                    // 美瞳图片
                    historyLensIconView
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(lens.name)
                            .font(.headline)
                            .fontWeight(.bold)
                            .foregroundColor(.gray.opacity(0.7))
                        
                        Text("类型: \(lens.type.displayName)")
                            .font(.caption)
                            .foregroundColor(.gray.opacity(0.5))
                    }
                    
                    Spacer()
                    
                    // 删除按钮
                    Button(action: onDelete) {
                        Image(systemName: "trash")
                            .font(.system(size: 14))
                            .foregroundColor(.red.opacity(0.6))
                            .padding(8)
                            .background(Color.red.opacity(0.1))
                            .clipShape(Circle())
                    }
                }
                
                // 使用进度条（灰色显示）
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("使用进度")
                            .font(.caption)
                            .foregroundColor(.gray.opacity(0.6))
                        Spacer()
                        if lens.type == .daily && lens.type.days < 1 {
                            // 日抛按小时显示
                            let hoursUsed = Calendar.current.dateComponents([.hour], from: lens.startDate, to: Date()).hour ?? 0
                            let totalHours = Int(lens.type.days * 24)
                            Text("\(hoursUsed)/\(totalHours) 小时")
                                .font(.caption)
                                .foregroundColor(.gray.opacity(0.4))
                        } else {
                            // 其他类型按天显示
                            let daysUsed = Calendar.current.dateComponents([.day], from: lens.startDate, to: Date()).day ?? 0
                            let totalDays = Int(lens.type.days)
                            Text("\(daysUsed)/\(totalDays) 天")
                                .font(.caption)
                                .foregroundColor(.gray.opacity(0.4))
                        }
                    }
                    
                    ProgressView(value: lens.usageProgress, total: 1.0)
                        .progressViewStyle(LinearProgressViewStyle(tint: Color.gray))
                        .frame(height: 8)
                        .background(Color.gray.opacity(0.2))
                        .cornerRadius(4)
                }
                
                // 护理液更换进度条（如果有护理液提醒）
                if let careFluid = lens.careFluidReminder {
                    let daysSinceChangeStart = Calendar.current.dateComponents([.day], from: careFluid.changeStartDate, to: Date()).day ?? 0
                    
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("护理液更换")
                                .font(.caption)
                                .foregroundColor(.gray.opacity(0.6))
                            Spacer()
                            Text("\(daysSinceChangeStart)/\(careFluid.frequency) 天")
                                .font(.caption)
                                .foregroundColor(.gray.opacity(0.4))
                        }
                        
                        ProgressView(value: careFluid.changeProgress, total: 1.0)
                            .progressViewStyle(LinearProgressViewStyle(tint: Color.gray))
                            .frame(height: 8)
                            .background(Color.gray.opacity(0.2))
                            .cornerRadius(4)
                    }
                }
                
                // 状态信息
                HStack {
                    // 已更换状态
                    Label("已更换", systemImage: "checkmark.circle.fill")
                        .font(.caption)
                        .foregroundColor(.gray)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(8)
                    
                    Spacer()
                    
                    // 更换日期
                    Text("更换时间: \(formattedDate(lens.createdDate))")
                        .font(.caption)
                        .foregroundColor(.gray.opacity(0.6))
                }
            }
            .padding()
            .background(Color.white)
            .cornerRadius(12)
            .shadow(color: Color.gray.opacity(0.1), radius: 8, x: 0, y: 4)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Color.gray.opacity(0.2), lineWidth: 1)
            )
            .opacity(0.6)
            .sheet(isPresented: $showImageSheet) {
                LensImageSheetView(
                    lens: lens,
                    customPink: customPink,
                    showImageSheet: $showImageSheet,
                    showImagePicker: $showImagePicker,
                    tempImage: $tempImage,
                    lensManager: lensManager
                )
            }
        }
        
        private func formattedDate(_ date: Date) -> String {
            let formatter = DateFormatter()
            formatter.dateStyle = .short
            formatter.locale = Locale(identifier: "zh_CN")
            return formatter.string(from: date)
        }
    }
}
