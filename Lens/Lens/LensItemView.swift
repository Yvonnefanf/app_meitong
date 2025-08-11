import SwiftUI
import AVFoundation
import Photos

struct LensItemView: View {
    let lens: LensItem
    let onDelete: () -> Void
    let onStartUsing: ((Date) -> Void)?
    
    @State private var showingStartDatePicker = false
    @State private var selectedStartDate = Date()
    @State private var showImageSheet = false
    @State private var showImagePicker = false
    @State private var showCamera = false
    @State private var tempImage: UIImage? = nil
    
    @EnvironmentObject var lensManager: LensManager
    
    // 自定义粉色
    private let customPink = Color(red: 219/255, green: 105/255, blue: 147/255)
    
    // 为了支持旧的API，提供默认的初始化方法
    init(lens: LensItem, onDelete: @escaping () -> Void) {
        self.lens = lens
        self.onDelete = onDelete
        self.onStartUsing = nil
    }
    
    // 新的初始化方法，支持开始使用回调
    init(lens: LensItem, onDelete: @escaping () -> Void, onStartUsing: @escaping (Date) -> Void) {
        self.lens = lens
        self.onDelete = onDelete
        self.onStartUsing = onStartUsing
    }
    
    private var daysRemaining: Double {
        if lens.isReplaced || lens.isInStock {
            return 0
        }
        let timeInterval = lens.expiryDate.timeIntervalSinceNow
        return max(0, timeInterval / (24 * 60 * 60))
    }
    
    private var statusColor: Color {
        if lens.isInStock {
            return .blue
        } else if lens.isReplaced {
            return .green
        } else if lens.isExpired {
            return .red
        } else if daysRemaining < 1 {
            return .orange
        } else {
            return customPink
        }
    }
    
    private var statusText: String {
        if lens.isInStock {
            return "囤货中"
        } else if lens.isReplaced {
            return "已更换"
        } else if lens.isExpired {
            return "已过期"
        } else if daysRemaining < 1 {
            let hours = Int(daysRemaining * 24)
            if hours <= 0 {
                return "即将到期"
            } else {
                return "剩余 \(hours) 小时"
            }
        } else if daysRemaining < 2 {
            return "明天到期"
        } else {
            let days = Int(daysRemaining)
            return "剩余 \(days) 天"
        }
    }
    
    private var statusImageName: String {
        lens.isExpired ? "eye.slash.fill" : "eye.fill"
    }

    private var lensStatusIconView: some View {
                ZStack {
                    Circle()
                        .fill(statusColor.opacity(0.2))
                        .frame(width: 36, height: 36)
            if let data = lens.imageData, let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 32, height: 32)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(statusColor, lineWidth: 2))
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
    }
    
    var body: some View {
        SwipeableCardView(
            content: {
                VStack(alignment: .leading, spacing: 12) {
                    LensHeaderView(
                        lens: lens,
                        customPink: customPink,
                        statusColor: statusColor,
                        showImageSheet: { showImageSheet = true },
                        onDelete: onDelete,
                        onStartUsing: onStartUsing,
                        showingStartDatePicker: $showingStartDatePicker,
                        selectedStartDate: $selectedStartDate
                    )
                    LensStatusInfoView(lens: lens, statusColor: statusColor, statusText: statusText, customPink: customPink)
                    
                    if !lens.isInStock {
                        LensProgressView(lens: lens, customPink: customPink, statusColor: statusColor)
                    }
                }
                .padding(16)
                .background(Color.white)
                .cornerRadius(16)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(customPink.opacity(0.3), lineWidth: 1)
                )
                .shadow(color: customPink.opacity(0.15), radius: 8, x: 0, y: 4)
                .opacity(lens.isReplaced ? 0.6 : 1.0)
            },
            onDelete: onDelete,
            onEdit: { /* 空实现，因为编辑逻辑在SwipeableCardView中处理 */ },
            lens: lens,
            lensManager: lensManager,
            isHistoryView: false
        )
        .sheet(isPresented: $showingStartDatePicker) {
            StartUsingDatePicker(
                selectedDate: $selectedStartDate,
                onConfirm: {
                    onStartUsing?(selectedStartDate)
                },
                onCancel: {
                    showingStartDatePicker = false
                }
            )
        }
        .sheet(isPresented: $showImageSheet) {
            LensImageSheetView(lens: lens, customPink: customPink, showImageSheet: $showImageSheet, showImagePicker: $showImagePicker, tempImage: $tempImage, lensManager: lensManager)
        }
    }
    
    private func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter.string(from: date)
    }
}

// 顶部 HStack：图标、标题、按钮区域
private struct LensHeaderView: View {
    let lens: LensItem
    let customPink: Color
    let statusColor: Color
    let showImageSheet: () -> Void
    let onDelete: () -> Void
    let onStartUsing: ((Date) -> Void)?
    @Binding var showingStartDatePicker: Bool
    @Binding var selectedStartDate: Date
    
    var body: some View {
        HStack {
            lensStatusIconView
            VStack(alignment: .leading, spacing: 2) {
                Text(lens.name)
                    .font(.headline.weight(.semibold))
                    .foregroundColor(lens.isReplaced ? .gray.opacity(0.7) : customPink.opacity(0.9))
                Text(lens.type.rawValue)
                    .font(.subheadline)
                    .foregroundColor(lens.isReplaced ? .gray.opacity(0.5) : customPink.opacity(0.6))
            }
            Spacer()
            HStack(spacing: 8) {
                if lens.isInStock && onStartUsing != nil {
                    Button(action: {
                        selectedStartDate = Date()
                        showingStartDatePicker = true
                    }) {
                        Text("开始使用")
                            .font(.system(size: 11))
                            .fontWeight(.medium)
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(customPink)
                            .cornerRadius(8)
                    }
                }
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
    }
    private var statusImageName: String {
        lens.isExpired ? "eye.slash.fill" : "eye.fill"
    }
        private var lensStatusIconView: some View {
        ZStack {
            Circle()
                .fill(statusColor.opacity(0.2))
                .frame(width: 36, height: 36)
            if let data = lens.imageData, let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 32, height: 32)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(statusColor, lineWidth: 2))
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
        .contentShape(Rectangle()) // 确保整个区域都可以点击
        .onTapGesture { 
            // 囤货也可以点击查看和更改图片
            print("LensHeaderView: 图片被点击，lens.isInStock = \(lens.isInStock), lens.name = \(lens.name)")
            showImageSheet() 
        }
    }
}

// 状态信息 HStack
private struct LensStatusInfoView: View {
    let lens: LensItem
    let statusColor: Color
    let statusText: String
    let customPink: Color
    var body: some View {
        HStack {
            Text(statusText)
                .font(.caption)
                .foregroundColor(lens.isExpired && !lens.isReplaced ? .red : statusColor)
                .fontWeight(.medium)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background((lens.isExpired && !lens.isReplaced ? Color.red : statusColor).opacity(0.1))
                .cornerRadius(8)
            Spacer()
            if lens.isInStock {
                Text("创建: \(formattedDate(lens.createdDate))")
                    .font(.caption)
                    .foregroundColor(customPink.opacity(0.6))
            } else {
                Text("到期: \(formattedDate(lens.expiryDate))")
                    .font(.caption)
                    .foregroundColor(customPink.opacity(0.6))
            }
        }
    }
    private func formattedDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter.string(from: date)
    }
}

// 进度条区块
private struct LensProgressView: View {
    let lens: LensItem
    let customPink: Color
    let statusColor: Color
    var body: some View {
        let totalDays = lens.type.days
        let usedDays = lens.isReplaced ? totalDays : max(0, totalDays - daysRemaining)
        VStack(spacing: 4) {
            HStack {
                Text("使用进度")
                    .font(.caption2)
                    .foregroundColor(customPink.opacity(0.6))
                Spacer()
                if totalDays < 1 {
                    let totalHours = Int(totalDays * 24)
                    let usedHours = Int(usedDays * 24)
                    Text("\(usedHours)/\(totalHours) 小时")
                        .font(.caption2)
                        .foregroundColor(customPink.opacity(0.6))
                } else {
                    let totalDaysInt = Int(totalDays)
                    let usedDaysInt = Int(usedDays)
                    Text("\(usedDaysInt)/\(totalDaysInt) 天")
                        .font(.caption2)
                        .foregroundColor(customPink.opacity(0.6))
                }
            }
            ProgressView(value: usedDays, total: totalDays)
                .progressViewStyle(LinearProgressViewStyle(tint: statusColor))
                .scaleEffect(x: 1, y: 0.8)
        }
    }
    private var daysRemaining: Double {
        if lens.isReplaced || lens.isInStock {
            return 0
        }
        let timeInterval = lens.expiryDate.timeIntervalSinceNow
        return max(0, timeInterval / (24 * 60 * 60))
    }
}

// 图片 Sheet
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
                Button("更换图片") { showUsePhotoSheet = true }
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
                Button("拍照/上传图片") { showUsePhotoSheet = true }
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

// 开始使用日期选择器
struct StartUsingDatePicker: View {
    @Binding var selectedDate: Date
    let onConfirm: () -> Void
    let onCancel: () -> Void
    
    private let customPink = Color(red: 219/255, green: 105/255, blue: 147/255)
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                Text("选择开始使用时间")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(customPink)
                    .padding(.top, 20)
                
                DatePicker("开始日期", selection: $selectedDate, displayedComponents: .date)
                    .datePickerStyle(WheelDatePickerStyle())
                    .labelsHidden()
                    .frame(maxHeight: 200)
                
                Spacer()
                
                HStack(spacing: 16) {
                    Button("取消") {
                        onCancel()
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(customPink.opacity(0.1))
                    .foregroundColor(customPink)
                    .cornerRadius(8)
                    
                    Button("确定") {
                        onConfirm()
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(customPink)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
                .padding(.horizontal)
                .padding(.bottom, 20)
            }
            .navigationBarHidden(true)
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        LensItemView(lens: LensItem(name: "日常美瞳", type: .daily)) {
            print("删除")
        }
        
        LensItemView(lens: LensItem(name: "囤货美瞳", type: .monthly, isInStock: true)) {
            print("删除")
        } onStartUsing: { date in
            print("开始使用: \(date)")
        }
    }
    .padding()
    .background(Color(red: 219/255, green: 105/255, blue: 147/255).opacity(0.1))
} 
