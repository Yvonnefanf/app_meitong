//
//  ContentView.swift
//  Lens
//
//  Created by Ying Huang on 04/07/2025.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var lensManager = LensManager.shared
    @State private var showingAddLens = false
    @State private var showingHistory = false
    @State private var showingTimeSettings = false

    @State private var showingWidget = false
    @State private var timer: Timer?
    @State private var lastCheckedExpired: Set<UUID> = []
    @State private var lastCheckedCareFluids: Set<UUID> = []

    
    // 自定义粉色
    private let customPink = Color(red: 219/255, green: 105/255, blue: 147/255)
    
    // 计算角标数量
    private var badgeCount: Int {
        let expiredLensCount = lensManager.lenses.filter { $0.isExpired && !$0.isReplaced }.count
        
        // 计算独立护理液的过期数量
        let expiredCareFluidCount = lensManager.careFluidItems.filter { $0.needsChange && !$0.isProcessed }.count
        
        // 计算美瞳关联护理液的过期数量
        let activeLenses = lensManager.lenses.filter { !$0.isInStock && !$0.isReplaced }
        let lensCareFluids = activeLenses.compactMap { $0.careFluidReminder }
        let expiredLensCareFluids = lensCareFluids.filter { $0.needsChange && !$0.isProcessed }.count
        
        let totalCount = expiredLensCount + expiredCareFluidCount + expiredLensCareFluids
        
        // 调试信息
        print("BadgeCount: 过期美瞳数量=\(expiredLensCount), 独立护理液过期数量=\(expiredCareFluidCount), 美瞳关联护理液过期数量=\(expiredLensCareFluids), 总数=\(totalCount)")
        
        return totalCount
    }
    
    var body: some View {
        NavigationView {
            GeometryReader { geometry in
                ZStack {
                    // 背景 - 改为白色
                    Color.white
                        .ignoresSafeArea()
                    
                    VStack {
                        // 顶部区域
                        TopButtonsView(
                            badgeCount: badgeCount,
                            customPink: customPink,
                            showingHistory: $showingHistory,
                            showingTimeSettings: $showingTimeSettings,
                            showingWidget: $showingWidget
                        )
                        .padding(.horizontal, 20)
                        .padding(.top, 10)
                    
                        // 中心区域 - 使用屏幕比例来定位
                        VStack(spacing: 8) {
                            // 美瞳图标 - 大小根据屏幕调整
                            Image("lens")
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: min(480, geometry.size.width * (UIDevice.current.userInterfaceIdiom == .pad ? 0.6 : 1.0)), 
                                       height: min(480, geometry.size.width * (UIDevice.current.userInterfaceIdiom == .pad ? 0.6 : 1.0)))
                        
                        // 新美瞳按钮
                        Button(action: { showingAddLens = true }) {
                                HStack(spacing: 1) {
                                Image(systemName: "plus.circle.fill")
                                        .font(.system(size: 14))
                                    Text("添加美瞳")
                                        .font(.system(size: 14))
                                    .fontWeight(.medium)
                            }
                            .foregroundColor(.white)
                                .padding(.horizontal, 24)
                                .padding(.vertical, 10)
                                .background(customPink)
                                .cornerRadius(20)
                        }
                        .scaleEffect(showingAddLens ? 0.95 : 1.0)
                        .animation(.easeInOut(duration: 0.1), value: showingAddLens)
                            .offset(y: -geometry.size.height * (UIDevice.current.userInterfaceIdiom == .pad ? 0.05 : 0.08)) // iPad上较小的偏移
                    }
                        .offset(y: -geometry.size.height * (UIDevice.current.userInterfaceIdiom == .pad ? 0.02 : 0.05)) // iPad上较小的整体偏移
                    
                    // 底部提示（如果有美瞳记录）
                    if !lensManager.lenses.isEmpty {
                            VStack(spacing: 8) {
                        HStack {
                            Image(systemName: "info.circle.fill")
                                .font(.caption)
                                        .foregroundColor(customPink.opacity(0.6))
                                Text("点击左上角查看所有美瞳和护理液记录")
                                .font(.caption)
                                        .foregroundColor(customPink.opacity(0.6))
                                }
                            // 美瞳过期提醒
                            let expiredLensCount = lensManager.lenses.filter { $0.isExpired && !$0.isReplaced }.count
                            if expiredLensCount > 0 {
                                HStack {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .font(.caption)
                                        .foregroundColor(.red)
                                    Text("您有 \(expiredLensCount) 副美瞳已过期")
                                        .font(.caption)
                                        .foregroundColor(.red)
                                        .fontWeight(.medium)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 4)
                                .background(Color.red.opacity(0.1))
                                .cornerRadius(8)
                            }
                            // 护理液需要更换提醒 - 只统计美瞳关联的护理液
                            let lensCareFluidNeedChangeCount = lensManager.lenses.filter { !$0.isInStock && !$0.isReplaced }.compactMap { $0.careFluidReminder }.filter { $0.needsChange && !$0.isProcessed }.count
                            
                            let totalCareFluidNeedChangeCount = lensCareFluidNeedChangeCount
                            
                            if totalCareFluidNeedChangeCount > 0 {
                                HStack {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .font(.caption)
                                        .foregroundColor(.orange)
                                    Text("您有 \(totalCareFluidNeedChangeCount) 瓶护理液需要更换")
                                        .font(.caption)
                                        .foregroundColor(.orange)
                                        .fontWeight(.medium)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 4)
                                .background(Color.orange.opacity(0.1))
                                .cornerRadius(8)
                            }

                        }
                        .padding(.top, 20)
                        }
                        
                        Spacer()
                        
                        // 底部logo
                        Image("logo")
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: UIDevice.current.userInterfaceIdiom == .pad ? 120 : 100, 
                                   height: UIDevice.current.userInterfaceIdiom == .pad ? 120 : 100)
                            .opacity(0.3)
                            .padding(.bottom, 30) // 给logo一些底部间距
                }
                
                // 添加美瞳弹窗
                if showingAddLens {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()
                        .onTapGesture {
                            // 收起键盘并关闭弹窗
                            UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                            showingAddLens = false
                        }
                    
                    AddLensView(lensManager: lensManager, onDismiss: {
                        showingAddLens = false
                    })
                        .transition(.scale.combined(with: .opacity))
                        .animation(.spring(response: 0.6, dampingFraction: 0.8), value: showingAddLens)
                        .allowsHitTesting(true) // 确保AddLensView可以接收点击
                }
                

                }
                
                // 小组件弹窗
                if showingWidget {
                    WidgetView(onDismiss: {
                        showingWidget = false
                    })
                        .transition(.scale.combined(with: .opacity))
                        .animation(.spring(response: 0.6, dampingFraction: 0.8), value: showingWidget)
                        .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
                }
            }
            .navigationTitle("")
            .navigationBarHidden(true)
        }
        .sheet(isPresented: $showingHistory) {
            LensHistoryView()
                .environmentObject(lensManager)
        }
        .sheet(isPresented: $showingTimeSettings) {
            TimeSettingsView()
        }
        .onOpenURL { url in
            if url.scheme == "lens" && url.host == "widget" {
                showingWidget = true
            }
        }
        .onAppear {
            NotificationManager.shared.requestPermission()
            startTimer()
            
            // 同步小组件数据
            lensManager.syncWithWidgetData()
            
            // 强制刷新界面数据
            lensManager.objectWillChange.send()
            
            // 延迟检查过期美瞳，避免在应用启动时立即弹窗
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                checkExpiredLenses()
            }
            
            // 检查护理液状态
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                let careFluidNeedChangeCount = lensManager.careFluidItems.filter { $0.needsChange && !$0.isProcessed }.count
                print("ContentView: Care fluid need change count: \(careFluidNeedChangeCount)")
                print("ContentView: Total care fluid items: \(lensManager.careFluidItems.count)")
                
                // 详细列出需要更换的护理液
                let needChangeFluids = lensManager.careFluidItems.filter { $0.needsChange && !$0.isProcessed }
                print("ContentView: Need change fluids:")
                for (index, careFluid) in needChangeFluids.enumerated() {
                    let nextChangeDate = Calendar.current.date(byAdding: .day, value: careFluid.frequency, to: careFluid.changeStartDate) ?? careFluid.changeStartDate
                    let daysSinceChange = Calendar.current.dateComponents([.day], from: careFluid.changeStartDate, to: Date()).day ?? 0
                    print("ContentView: Need change fluid \(index): frequency=\(careFluid.frequency) days, changeStartDate=\(careFluid.changeStartDate), nextChangeDate=\(nextChangeDate), daysSinceChange=\(daysSinceChange)")
                }
                
                // 列出所有护理液
                print("ContentView: All care fluids:")
                for (index, careFluid) in lensManager.careFluidItems.enumerated() {
                    let nextChangeDate = Calendar.current.date(byAdding: .day, value: careFluid.frequency, to: careFluid.changeStartDate) ?? careFluid.changeStartDate
                    let daysSinceChange = Calendar.current.dateComponents([.day], from: careFluid.changeStartDate, to: Date()).day ?? 0
                    print("ContentView: Care fluid \(index): frequency=\(careFluid.frequency) days, changeStartDate=\(careFluid.changeStartDate), nextChangeDate=\(nextChangeDate), daysSinceChange=\(daysSinceChange), needsChange=\(careFluid.needsChange), isProcessed=\(careFluid.isProcessed)")
                }
                
                // 检查并显示护理液过期弹窗
                checkExpiredCareFluids()
                
                // 强制再次刷新界面，确保badge显示正确
                lensManager.objectWillChange.send()
            }
        }
        .onDisappear {
            stopTimer()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            // 应用回到前台时重新加载数据
            lensManager.reloadCareFluidItems()
            // 同步小组件数据
            lensManager.syncWithWidgetData()
            // 强制刷新界面
            lensManager.objectWillChange.send()
        }
    }
    
    private func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
            // 每秒更新一次，用于实时更新美瞳状态
            lensManager.objectWillChange.send()
            
            // 更新应用角标
            let expiredLensCount = lensManager.lenses.filter { $0.isExpired && !$0.isReplaced }.count
            let expiredCareFluidCount = lensManager.careFluidItems.filter { $0.needsChange && !$0.isProcessed }.count
            
            // 计算美瞳关联护理液的过期数量
            let activeLenses = lensManager.lenses.filter { !$0.isInStock && !$0.isReplaced }
            let lensCareFluids = activeLenses.compactMap { $0.careFluidReminder }
            let expiredLensCareFluids = lensCareFluids.filter { $0.needsChange && !$0.isProcessed }.count
            
            let totalExpiredCount = expiredLensCount + expiredCareFluidCount + expiredLensCareFluids
            NotificationManager.shared.updateAppBadge(expiredCount: totalExpiredCount)
            
            // 检查新过期的美瞳
            checkExpiredLenses()
            
            // 检查护理液过期
            checkExpiredCareFluids()
        }
    }
    
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
    
    private func checkExpiredLenses() {
        let currentExpiredLenses = lensManager.lenses.filter { $0.isExpired && !$0.isReplaced }
        let currentExpiredIds = Set(currentExpiredLenses.map { $0.id })
        
        // 找出新过期的美瞳（之前没有过期，现在过期了）
        let newExpiredIds = currentExpiredIds.subtracting(lastCheckedExpired)
        let newExpiredLenses = currentExpiredLenses.filter { newExpiredIds.contains($0.id) }
        
        // 更新已检查的过期美瞳列表
        lastCheckedExpired = currentExpiredIds
        
        // 如果有新过期的美瞳，显示弹窗
        if !newExpiredLenses.isEmpty {
            NotificationManager.shared.checkAndShowExpiredLensAlerts(
                lenses: newExpiredLenses,
                onReplace: { lens in
                    // 用户选择已更换，标记为已更换而不是删除
                    lensManager.markAsReplaced(lens)
                },
                onRemindLater: { lens in
                    // 用户选择稍后提醒，30分钟后再次检查
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1800) { // 30分钟
                        if lensManager.lenses.contains(where: { $0.id == lens.id && $0.isExpired && !$0.isReplaced }) {
                            NotificationManager.shared.showExpiredLensAlert(
                                for: lens,
                                onReplace: { lensManager.markAsReplaced(lens) },
                                onRemindLater: {  }
                            )
                        }
                    }
                }
            )
        }
    }
    
    private func checkExpiredCareFluids() {
        // 获取独立护理液中需要更换的
        let needChangeFluids = lensManager.careFluidItems.filter { $0.needsChange && !$0.isProcessed }
        
        // 获取美瞳关联护理液中需要更换的
        let activeLenses = lensManager.lenses.filter { !$0.isInStock && !$0.isReplaced }
        let lensCareFluids = activeLenses.compactMap { $0.careFluidReminder }
        let needChangeLensCareFluids = lensCareFluids.filter { $0.needsChange && !$0.isProcessed }
        
        // 合并所有需要更换的护理液
        let allNeedChangeFluids = needChangeFluids + needChangeLensCareFluids
        let currentNeedChangeIds = Set(allNeedChangeFluids.map { $0.id })
        
        // 找出新需要更换的护理液（之前不需要更换，现在需要更换了）
        let newNeedChangeIds = currentNeedChangeIds.subtracting(lastCheckedCareFluids)
        let newNeedChangeFluids = allNeedChangeFluids.filter { newNeedChangeIds.contains($0.id) }
        
        // 更新已检查的护理液列表
        lastCheckedCareFluids = currentNeedChangeIds
        
        // 如果有新需要更换的护理液，显示弹窗
        if !newNeedChangeFluids.isEmpty {
            NotificationManager.shared.checkAndShowExpiredCareFluidAlerts(
                careFluids: newNeedChangeFluids,
                onReplace: { careFluid in
                    // 检查是独立护理液还是美瞳关联护理液
                    if lensManager.careFluidItems.contains(where: { $0.id == careFluid.id }) {
                        // 独立护理液
                        lensManager.processCareFluid(careFluid)
                    } else {
                        // 美瞳关联护理液
                        if let lens = activeLenses.first(where: { $0.careFluidReminder?.id == careFluid.id }) {
                            lensManager.resetLensCareFluidReminder(lens)
                        }
                    }
                },
                onRemindLater: { careFluid in
                    // 用户选择稍后提醒，30分钟后再次检查
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1800) { // 30分钟
                        let currentIndependentFluids = lensManager.careFluidItems.filter { $0.needsChange && !$0.isProcessed }
                        let currentActiveLenses = lensManager.lenses.filter { !$0.isInStock && !$0.isReplaced }
                        let currentLensCareFluids = currentActiveLenses.compactMap { $0.careFluidReminder }
                        let currentNeedChangeLensCareFluids = currentLensCareFluids.filter { $0.needsChange && !$0.isProcessed }
                        let allCurrentNeedChangeFluids = currentIndependentFluids + currentNeedChangeLensCareFluids
                        
                        if allCurrentNeedChangeFluids.contains(where: { $0.id == careFluid.id }) {
                            NotificationManager.shared.showExpiredCareFluidAlert(
                                for: careFluid,
                                onReplace: {
                                    if lensManager.careFluidItems.contains(where: { $0.id == careFluid.id }) {
                                        lensManager.processCareFluid(careFluid)
                                    } else {
                                        if let lens = currentActiveLenses.first(where: { $0.careFluidReminder?.id == careFluid.id }) {
                                            lensManager.resetLensCareFluidReminder(lens)
                                        }
                                    }
                                },
                                onRemindLater: {  }
                            )
                        }
                    }
                }
            )
        }
    }
    

}

#Preview {
    ContentView()
}

// 顶部按钮视图
struct TopButtonsView: View {
    let badgeCount: Int
    let customPink: Color
    @Binding var showingHistory: Bool
    @Binding var showingTimeSettings: Bool
    @Binding var showingWidget: Bool
    
    var body: some View {
        HStack {
            // 左上角按钮组 - 记录和时间设置
            VStack(spacing: 10) {
                // 记录按钮
                Button(action: { showingHistory = true }) {
                    VStack(spacing: 0) {
                        ZStack {
                            Image("notes")
                                .resizable()
                                .frame(width: 80, height: 80)
                            
                            // 显示过期数量角标 - 放在图片右上角
                            if badgeCount > 0 {
                                Text("\(badgeCount)")
                                    .font(.system(size: 8))
                                    .fontWeight(.bold)
                                    .foregroundColor(.white)
                                    .frame(minWidth: 12, minHeight: 12)
                                    .background(Color.red)
                                    .cornerRadius(6)
                                    .offset(x: 25, y: -25)
                            }
                        }
                        
                        Text("记录")
                            .font(.system(size: 10))
                            .fontWeight(.medium)
                    }
                    .foregroundColor(customPink.opacity(0.8))
                }
                
                // 时间设置按钮
                Button(action: { 
                    showingTimeSettings = true
                }) {
                    VStack(spacing: 0) {
                        Image("clock")
                            .resizable()
                            .frame(width: 70, height: 70)
                        
                        Text("时间设置")
                            .font(.system(size: 10))
                            .fontWeight(.medium)
                    }
                    .foregroundColor(customPink.opacity(0.8))
                }
            }
            
            Spacer()
            
            // 右上角按钮组 - 小组件和时间设置对齐
            VStack(spacing: 10) {
                // 小组件按钮 - 和记录按钮对齐
                Button(action: { 
                    showingWidget = true
                }) {
                    VStack(spacing: 0) {
                        Image("puzzle")
                            .resizable()
                            .frame(width: 80, height: 80)
                        
                        Text("小组件")
                            .font(.system(size: 10))
                            .fontWeight(.medium)
                    }
                    .foregroundColor(customPink.opacity(0.8))
                }
                
                // 占位空间 - 和时间设置按钮对齐
                VStack(spacing: 0) {
                    Color.clear
                        .frame(width: 80, height: 70)
                    
                    Text("")
                        .font(.system(size: 10))
                        .fontWeight(.medium)
                }
                .opacity(0)
            }
        }
    }
}

#Preview {
    ContentView()
}
