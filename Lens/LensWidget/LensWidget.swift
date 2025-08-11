//
//  LensWidget.swift
//  LensWidget
//
//  Created by Ying Huang on 26/07/2025.
//

import WidgetKit
import SwiftUI
import AppIntents

// 图片压缩函数
func compressImage(_ image: UIImage, maxSize: CGSize) -> UIImage {
    let originalSize = image.size
    
    // 如果图片已经足够小，直接返回
    if originalSize.width <= maxSize.width && originalSize.height <= maxSize.height {
        return image
    }
    
    // 计算缩放比例
    let scaleX = maxSize.width / originalSize.width
    let scaleY = maxSize.height / originalSize.height
    let scale = min(scaleX, scaleY)
    
    // 计算新的尺寸
    let newSize = CGSize(width: originalSize.width * scale, height: originalSize.height * scale)
    
    // 创建压缩后的图片
    UIGraphicsBeginImageContextWithOptions(newSize, false, 0.0)
    image.draw(in: CGRect(origin: .zero, size: newSize))
    let compressedImage = UIGraphicsGetImageFromCurrentImageContext()
    UIGraphicsEndImageContext()
    
    return compressedImage ?? image
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> SimpleEntry {
        SimpleEntry(date: Date(), lenses: [], currentLensIndex: 0)
    }

    func getSnapshot(in context: Context, completion: @escaping (SimpleEntry) -> ()) {
        let now = Date()
        if let lens = getMostUrgentLensOnly() {
            let entry = SimpleEntry(date: now, lenses: [lens], currentLensIndex: 0)
            completion(entry)
        } else {
            let entry = SimpleEntry(date: now, lenses: [], currentLensIndex: 0)
            completion(entry)
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SimpleEntry>) -> ()) {
        let now = Date()
        if let lens = getMostUrgentLensOnly() {
            let entry = SimpleEntry(date: now, lenses: [lens], currentLensIndex: 0)
            let timeline = Timeline(entries: [entry], policy: .after(Calendar.current.date(byAdding: .second, value: 5, to: now) ?? now))
            completion(timeline)
        } else {
            let entry = SimpleEntry(date: now, lenses: [], currentLensIndex: 0)
            let timeline = Timeline(entries: [entry], policy: .after(Calendar.current.date(byAdding: .second, value: 5, to: now) ?? now))
            completion(timeline)
        }
    }
    
    // 获取最紧急的美瞳（只有一个）
    private func getMostUrgentLensOnly() -> LensItem? {
        let userDefaults = UserDefaults(suiteName: "group.com.twinplanaet.Lens")
        print("Widget: Checking UserDefaults for widget lenses data...")
        
        // 检查购买状态（从App Group读取）
        let isPurchased = userDefaults?.bool(forKey: "widget_purchased") ?? false
        let hasUsedTrial = userDefaults?.bool(forKey: "widget_trial_used") ?? false
        let trialStartDate = userDefaults?.object(forKey: "widget_trial_start") as? Date
        
        print("Widget: === Trial/Purchase Debug ===")
        print("Widget: isPurchased: \(isPurchased)")
        print("Widget: hasUsedTrial: \(hasUsedTrial)")
        print("Widget: trialStartDate: \(trialStartDate?.description ?? "nil")")
        
        // 检查试用是否在24小时内
        let isTrialValid = hasUsedTrial && trialStartDate != nil && 
            Date().timeIntervalSince(trialStartDate!) < 24 * 60 * 60
        
        print("Widget: isTrialValid: \(isTrialValid)")
        if hasUsedTrial && trialStartDate != nil {
            let hoursSinceTrial = Date().timeIntervalSince(trialStartDate!) / (60 * 60)
            print("Widget: Hours since trial: \(hoursSinceTrial)")
        }
        print("Widget: =========================")
        
        // 如果没有购买且试用无效，返回nil
        if !isPurchased && !isTrialValid {
            print("Widget: Widget not purchased and trial not valid")
            return nil
        }
        
        // 读取主应用计算好的最紧急美瞳数据（轻量级）
        guard let data = userDefaults?.data(forKey: "lenses") else { 
            print("Widget: No lenses data found in UserDefaults")
            // 尝试触发主应用更新数据
            userDefaults?.set(Date(), forKey: "widgetDataUpdateTrigger")
            userDefaults?.synchronize()
            return nil 
        }
        
        // 检查数据是否为空
        if data.count == 0 {
            print("Widget: Empty lenses data found")
            return nil
        }
        
        print("Widget: Found data with size: \(data.count) bytes")
        
        // 限制数据大小 - 如果数据太大，跳过但不删除
        if data.count > 1024 * 1024 { // 1MB限制
            print("Widget: Data too large (\(data.count) bytes), skipping but not deleting")
            return nil
        }
        
        do {
            let allLenses = try JSONDecoder().decode([LensItem].self, from: data)
            print("Widget: Successfully decoded \(allLenses.count) lenses")
            
            // 获取使用中的美瞳
            let activeLenses = allLenses.filter { !$0.isInStock && !$0.isReplaced }
            print("Widget: Found \(activeLenses.count) active lenses")
            

            
            // 如果没有活跃美瞳，返回nil
            guard !activeLenses.isEmpty else {
                print("Widget: No active lenses found, returning nil")
                return nil
            }
            
            // 找到最紧急的美瞳 - 优先级：过期/需要更换 > 剩余时间
            let mostUrgentLens = activeLenses.min { lens1, lens2 in
                // 检查是否过期
                let lens1Expired = lens1.isExpired
                let lens2Expired = lens2.isExpired
                
                // 检查护理液是否需要更换
                let lens1CareFluidNeedsChange = lens1.careFluidReminder?.needsChange ?? false
                let lens2CareFluidNeedsChange = lens2.careFluidReminder?.needsChange ?? false
                
                // 优先级1：过期美瞳 > 未过期美瞳
                if lens1Expired != lens2Expired {
                    return lens1Expired && !lens2Expired
                }
                
                // 优先级2：护理液需要更换 > 护理液正常
                if lens1CareFluidNeedsChange != lens2CareFluidNeedsChange {
                    return lens1CareFluidNeedsChange && !lens2CareFluidNeedsChange
                }
                
                // 优先级3：如果都过期或都需要更换护理液，比较剩余时间
                let lens1Remaining = lens1.expiryDate.timeIntervalSinceNow
                let lens2Remaining = lens2.expiryDate.timeIntervalSinceNow
                
                // 如果美瞳剩余寿命相近，比较护理液剩余寿命
                if abs(lens1Remaining - lens2Remaining) < 3600 { // 1小时内的差异
                    let careFluid1NextChange = lens1.careFluidReminder.map { Calendar.current.date(byAdding: .day, value: $0.frequency, to: $0.changeStartDate) ?? $0.changeStartDate } ?? Date.distantFuture
                    let careFluid2NextChange = lens2.careFluidReminder.map { Calendar.current.date(byAdding: .day, value: $0.frequency, to: $0.changeStartDate) ?? $0.changeStartDate } ?? Date.distantFuture
                    let careFluid1Remaining = careFluid1NextChange.timeIntervalSinceNow
                    let careFluid2Remaining = careFluid2NextChange.timeIntervalSinceNow
                    return careFluid1Remaining < careFluid2Remaining
                }
                
                return lens1Remaining < lens2Remaining
            }
            
            if let urgentLens = mostUrgentLens {
                print("Widget: Most urgent lens: '\(urgentLens.name)' - expiry: \(urgentLens.expiryDate), usageProgress: \(urgentLens.usageProgress)")
                print("Widget: Lens image data size: \(urgentLens.imageData?.count ?? 0) bytes")
                if let careFluid = urgentLens.careFluidReminder {
                    let nextChangeDate = Calendar.current.date(byAdding: .day, value: careFluid.frequency, to: careFluid.changeStartDate) ?? careFluid.changeStartDate
                    let daysSinceChange = Calendar.current.dateComponents([.day], from: careFluid.changeStartDate, to: Date()).day ?? 0
                    print("Widget: Care fluid - nextChangeDate: \(nextChangeDate), needsChange: \(careFluid.needsChange), daysSinceChange: \(daysSinceChange), changeStartDate: \(careFluid.changeStartDate)")
                }
                return urgentLens
            } else {
                print("Widget: No active lenses found")
                return nil
            }
        } catch {
            print("Widget: Error decoding lenses: \(error)")
            return nil
        }
    }
        

    }


struct SimpleEntry: TimelineEntry {
    let date: Date
    let lenses: [LensItem] // 空数组，不处理数据
    let currentLensIndex: Int // 固定为0
}

struct LensWidgetEntryView : View {
    var entry: Provider.Entry
    @Environment(\.widgetFamily) var family
    
    // 自定义粉色
    private let customPink = Color(red: 219/255, green: 105/255, blue: 147/255)
    // 护理液蓝色
    private let careFluidBlue = Color(red: 135/255, green: 206/255, blue: 235/255)
    


    var body: some View {
        ZStack {
            // 强制使用白色背景
            Color.white
                .ignoresSafeArea()
            
            if entry.lenses.isEmpty {
                // 检查购买状态
                let userDefaults = UserDefaults(suiteName: "group.com.twinplanaet.Lens")
                let isPurchased = userDefaults?.bool(forKey: "widget_purchased") ?? false
                let hasUsedTrial = userDefaults?.bool(forKey: "widget_trial_used") ?? false
                let trialStartDate = userDefaults?.object(forKey: "widget_trial_start") as? Date
                
                // 检查试用是否在24小时内
                let isTrialValid = hasUsedTrial && trialStartDate != nil && 
                    Date().timeIntervalSince(trialStartDate!) < 24 * 60 * 60
                
                if !isPurchased && !isTrialValid {
                    // 未购买且试用无效时的显示
                    VStack(spacing: 8) {
                        Text("小组件功能")
                            .font(.headline)
                            .foregroundColor(customPink.opacity(0.8))
                            .fontWeight(.medium)
                        
                        Text("试用或购买解锁")
                            .font(.caption)
                            .foregroundColor(customPink.opacity(0.6))
                    }
                    .padding(12)
                    .contentShape(Rectangle())
                    .widgetURL(URL(string: "lens://widget"))
                } else {
                    // 已购买但暂无美瞳时的显示
                    VStack(spacing: 8) {
                        Text("暂无美瞳")
                            .font(.headline)
                            .foregroundColor(customPink.opacity(0.6))
                            .fontWeight(.medium)
                        
                        Text("点击添加美瞳")
                            .font(.caption)
                            .foregroundColor(customPink.opacity(0.4))
                    }
                    .padding(12)
                    .contentShape(Rectangle())
                    .widgetURL(URL(string: "lens://"))
                }
            } else {
                // 有美瞳时的显示 - 新布局
                let currentLens = entry.lenses[entry.currentLensIndex]
                
                VStack(spacing: 8) {
                    // 主要内容区域 - 点击进入应用
                    HStack(spacing: 12) {
                        // 左边：图片 + 名称
                        VStack(spacing: 4) {
                            // 用户上传的美瞳图片或默认眼睛图标
                            if let imageData = currentLens.imageData, let uiImage = UIImage(data: imageData) {
                                // 压缩图片以适应小组件限制
                                let compressedImage = compressImage(uiImage, maxSize: CGSize(width: 80, height: 80))
                                Image(uiImage: compressedImage)
                                    .resizable()
                                    .aspectRatio(contentMode: .fill)
                                    .frame(width: 40, height: 40)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            } else {
                                Image(systemName: "eye.fill")
                                    .font(.system(size: 24))
                                    .foregroundColor(customPink)
                                    .frame(width: 40, height: 40)
                                    .background(Color.gray.opacity(0.1))
                                    .cornerRadius(8)
                            }
                            
                            // 美瞳名称
                            Text(currentLens.name)
                                .font(.caption)
                                .foregroundColor(customPink)
                                .fontWeight(.regular)
                                .lineLimit(1)
                                .multilineTextAlignment(.center)
                        }
                        .frame(width: 60)
                        .frame(maxHeight: .infinity, alignment: .center)
                        
                        // 中间：灰色竖线
                        Rectangle()
                            .fill(Color.gray.opacity(0.3))
                            .frame(width: 1, height: 60)
                        
                        // 右边：进度条
                        VStack(spacing: 6) {
                            // 美瞳使用进度
                            VStack(spacing: 2) {
                                HStack {
                                    Text("使用进度")
                                        .font(.caption2)
                                        .foregroundColor(customPink)
                                    Spacer()
                                    if currentLens.isExpired {
                                        Text("⚠️")
                                            .font(.caption2)
                                            .foregroundColor(.red)
                                            .fontWeight(.bold)
                                    } else {
                                        Text("\(Int(currentLens.usageProgress * 100))%")
                                            .font(.caption2)
                                            .foregroundColor(customPink)
                                            .fontWeight(.bold)
                                    }
                                }
                                
                                // 进度条
                                ZStack(alignment: .leading) {
                                    Rectangle()
                                        .fill(Color.gray.opacity(0.2))
                                        .frame(width: 90, height: 4)
                                        .cornerRadius(2)
                                    
                                    Rectangle()
                                        .fill(currentLens.isExpired ? Color.red : customPink)
                                        .frame(width: 90 * CGFloat(currentLens.usageProgress), height: 4)
                                        .cornerRadius(2)
                                }
                                .offset(y: -8)
                            }
                            
                            // 护理液进度（如果有）
                            if let careFluid = currentLens.careFluidReminder {
                                let daysSinceChange = Calendar.current.dateComponents([.day], from: careFluid.changeStartDate, to: Date()).day ?? 0
                                
                                VStack(spacing: 2) {
                                    HStack {
                                        Text("护理液")
                                            .font(.caption2)
                                            .foregroundColor(careFluidBlue)
                                        Spacer()
                                        if daysSinceChange >= careFluid.frequency {
                                            Text("⚠️")
                                                .font(.caption2)
                                                .foregroundColor(.red)
                                                .fontWeight(.bold)
                                        } else {
                                            Text("\(daysSinceChange)/\(careFluid.frequency)天")
                                                .font(.caption2)
                                                .foregroundColor(careFluidBlue)
                                        }
                                    }
                                    
                                    // 护理液进度条
                                    ZStack(alignment: .leading) {
                                        Rectangle()
                                            .fill(Color.gray.opacity(0.2))
                                            .frame(width: 90, height: 4)
                                            .cornerRadius(2)
                                        
                                        Rectangle()
                                            .fill(daysSinceChange >= careFluid.frequency ? Color.red : careFluidBlue)
                                            .frame(width: 90 * CGFloat(careFluid.changeProgress), height: 4)
                                            .cornerRadius(2)
                                    }
                                    .offset(y: -8)
                                }
                            }
                        }
                        .frame(maxHeight: .infinity, alignment: .center)
                    }
                    .contentShape(Rectangle())
                    .widgetURL(URL(string: "lens://"))
                    
                    // 底部按钮区域 - 使用 AppIntent
                    HStack(spacing: 8) {
                        if #available(iOSApplicationExtension 17.0, *) {
                            Button(intent: ReplaceLensIntent(lensId: currentLens.id.uuidString)) {
                                Text("丢弃美瞳")
                                    .font(.caption2)
                                    .fontWeight(.medium)
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 20)
                                    .background(customPink)
                                    .cornerRadius(10)
                            }
                            .buttonStyle(PlainButtonStyle())
                            
                            if currentLens.careFluidReminder != nil {
                                Button(intent: ReplaceCareFluidIntent(lensId: currentLens.id.uuidString)) {
                                    Text("更换护理液")
                                        .font(.caption2)
                                        .fontWeight(.medium)
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity)
                                        .frame(height: 20)
                                        .background(careFluidBlue)
                                        .cornerRadius(10)
                                }
                                .buttonStyle(PlainButtonStyle())
                            }
                        } else {
                            // iOS 16 及以下版本的兼容处理
                            Text("更换美瞳")
                                .font(.caption2)
                                .fontWeight(.medium)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 20)
                                .background(customPink)
                                .cornerRadius(10)
                                .contentShape(Rectangle())
                                .widgetURL(URL(string: "lens://replaceLens?lensId=\(currentLens.id)"))
                            
                            if currentLens.careFluidReminder != nil {
                                Text("更换护理液")
                                    .font(.caption2)
                                    .fontWeight(.medium)
                                    .foregroundColor(.white)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 20)
                                    .background(careFluidBlue)
                                    .cornerRadius(10)
                                    .contentShape(Rectangle())
                                    .widgetURL(URL(string: "lens://replaceCareFluid?lensId=\(currentLens.id)"))
                            }
                        }
                    }
                    .padding(.horizontal, 4)
                }
                .padding(12)
            }
        }
        .preferredColorScheme(.light)
    }
}

struct LensWidget: Widget {
    let kind: String = "LensWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider()) { entry in
            if #available(iOSApplicationExtension 17.0, *) {
                LensWidgetEntryView(entry: entry)
                    .containerBackground(for: .widget) {
                        Color.white
                    }
            } else {
                LensWidgetEntryView(entry: entry)
            }
        }
        .configurationDisplayName("综合提醒")
        .description("显示美瞳使用进度和护理液更换提醒")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled() // 禁用内容边距，支持滑动
    }
}
