import SwiftUI
import StoreKit

struct WidgetView: View {
    let onDismiss: () -> Void
    
    // 自定义粉色
    private let customPink = Color(red: 219/255, green: 105/255, blue: 147/255)
    
    // 使用PurchaseManager
    @StateObject private var purchaseManager = PurchaseManager.shared
    
    // StoreKit 相关状态
    @State private var products: [Product] = []
    @State private var isPurchasing = false
    
    // 新增：显示添加小组件引导
    @State private var showAddWidgetGuide = false
    
    init(onDismiss: @escaping () -> Void) {
        self.onDismiss = onDismiss
    }
    
    // 检查用户是否已经试用过（无论是否过期）
    private var hasEverUsedTrial: Bool {
        return purchaseManager.getTrialStatus().hasUsed
    }
    
    var body: some View {
        ZStack {
            // 背景遮罩
            Color.black.opacity(0.5)
                .ignoresSafeArea()
                .onTapGesture {
                    onDismiss()
                }
            
            // 独立弹窗内容
            VStack(spacing: 0) {
                // 上半部分：标题、图片、文字
                VStack(spacing: 8) {
                    // 标题
                    HStack {
                        Image(systemName: "rectangle.stack.fill")
                            .font(.title2)
                            .foregroundColor(customPink)
                        Text("小组件功能")
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(customPink)
                    }
                    .padding(.top, 40)
                    
                    // ad.png 图片居中靠上
                    Image("ad")
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 300, height: 180) // 固定尺寸，强制图片变大
                        .padding(.top, 10)
                    
                    // 宣传文字
                    VStack(alignment: .leading, spacing: 6) {
                        Text("• 自动显示最紧急美瞳 / 护理液")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.black)
                        
                        Text("• 无需打开 App，一目了然")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.black)
                        
                        Text("• 每日更新状态进度，及时提醒")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.black)
                        
                        Text("• 过期自动高亮，避免遗漏")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundColor(.black)
                    }
                    .padding(.horizontal, 30)
                    .padding(.top, 16)
                }
                
                Spacer()
                
                // 下半部分：按钮（固定在底部）
                VStack(spacing: 12) {
                    if !purchaseManager.isPurchased {
                        // 购买按钮（主要按钮，粉色背景）
                        Button(action: {
                            Task {
                                await purchaseWidget()
                            }
                        }) {
                            HStack {
                                if isPurchasing {
                                    ProgressView()
                                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                        .scaleEffect(0.8)
                                } else {
                                    Image(systemName: "cart.fill")
                                        .font(.system(size: 16))
                                }
                                Text(isPurchasing ? "购买中..." : "¥1.8 解锁完整功能")
                                    .font(.headline)
                                    .fontWeight(.semibold)
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(isPurchasing ? Color.gray : customPink)
                            .cornerRadius(12)
                        }
                        .disabled(isPurchasing || purchaseManager.isCheckingPurchase)
                        
                        // 免费试用按钮（次要按钮，边框样式）
                        Button(action: {
                            startTrial()
                        }) {
                            HStack {
                                Image(systemName: "gift.fill")
                                    .font(.system(size: 16))
                                Text("免费试用24小时")
                                    .font(.headline)
                                    .fontWeight(.semibold)
                            }
                            .foregroundColor(hasEverUsedTrial ? .gray : customPink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 16)
                            .background(hasEverUsedTrial ? Color.gray.opacity(0.1) : customPink.opacity(0.1))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(hasEverUsedTrial ? Color.gray : customPink, lineWidth: 2)
                            )
                            .cornerRadius(12)
                        }
                        .disabled(hasEverUsedTrial || isPurchasing || purchaseManager.isCheckingPurchase)
                        
                        // 恢复购买按钮
                        Button(action: {
                            Task {
                                await restorePurchases()
                            }
                        }) {
                            Text(purchaseManager.isCheckingPurchase ? "检查中..." : "恢复购买")
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(customPink)
                        }
                        .padding(.top, 8)
                        .disabled(isPurchasing || purchaseManager.isCheckingPurchase)
                    } else {
                        // 已购买状态
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title2)
                                .foregroundColor(.green)
                            Text("已解锁完整功能")
                                .font(.headline)
                                .fontWeight(.semibold)
                                .foregroundColor(.green)
                        }
                        .padding(.vertical, 16)
                    }
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 30)
            }
            .frame(maxWidth: UIScreen.main.bounds.width * 0.9, maxHeight: UIScreen.main.bounds.height * 0.75)
            .background(Color.white)
            .cornerRadius(20)
            .shadow(color: Color.black.opacity(0.3), radius: 25, x: 0, y: 15)
            .scaleEffect(showAddWidgetGuide ? 0.95 : 1.0)
            .animation(.spring(response: 0.6, dampingFraction: 0.8), value: showAddWidgetGuide)
        }
        .onAppear {
            Task {
                await loadProducts()
                // 移除自动检查购买状态，只有用户点击"恢复购买"时才检查
            }
        }
        .sheet(isPresented: $showAddWidgetGuide) {
            AddWidgetGuideView()
        }
    }
    
    private func loadProducts() async {
        do {
            let productIds = ["com.twinplanet.Lens.tool"]
            let products = try await Product.products(for: productIds)
            await MainActor.run {
                self.products = products
            }
        } catch {
            print("加载产品失败: \(error)")
        }
    }
    
    private func startTrial() {
        // 使用PurchaseManager设置试用状态
        purchaseManager.setTrialUsed()
        
        // 延迟显示添加小组件引导
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            showAddWidgetGuide = true
        }
    }
    
    private func purchaseWidget() async {
        do {
            // 获取产品信息
            let productIds = ["com.twinplanet.Lens.tool"]
            let products = try await Product.products(for: productIds)
            
            guard let product = products.first else {
                print("未找到产品")
                return
            }
            
            // 开始购买
            isPurchasing = true
            let result = try await product.purchase()
            
            switch result {
            case .success(let verification):
                // 购买成功
                await MainActor.run {
                    purchaseManager.setPurchased(true)
                    isPurchasing = false
                }
                print("购买成功")
                
                // 延迟显示添加小组件引导
                await MainActor.run {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        showAddWidgetGuide = true
                    }
                }
                
            case .userCancelled:
                await MainActor.run {
                    isPurchasing = false
                }
                print("用户取消购买")
                
            case .pending:
                await MainActor.run {
                    isPurchasing = false
                }
                print("购买待处理")
                
            @unknown default:
                await MainActor.run {
                    isPurchasing = false
                }
                print("未知购买状态")
            }
            
        } catch {
            await MainActor.run {
                isPurchasing = false
            }
            print("购买失败: \(error)")
        }
    }
    
    private func restorePurchases() async {
        let success = await purchaseManager.restorePurchases()
        
        await MainActor.run {
            if success {
                print("恢复购买成功")
                // 成功时显示成功提示并延迟显示添加小组件引导
                showSuccessAlert()
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    showAddWidgetGuide = true
                }
            } else {
                print("未找到可恢复的购买记录")
                // 失败时显示未找到购买记录的提示
                showNotFoundAlert()
            }
        }
    }
    
    private func showSuccessAlert() {
        let alert = UIAlertController(
            title: "恢复成功",
            message: "已成功恢复您的购买记录，功能已解锁！",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "好的", style: .default))
        
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController?.present(alert, animated: true)
        }
    }
    
    private func showNotFoundAlert() {
        let alert = UIAlertController(
            title: "未查询到购买记录",
            message: "未找到与当前 Apple ID 关联的购买记录。请确认您使用的是购买时的同一个 Apple ID。",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "好的", style: .default))
        
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            window.rootViewController?.present(alert, animated: true)
        }
    }
}

// 新增：添加小组件引导视图
struct AddWidgetGuideView: View {
    @Environment(\.presentationMode) private var presentationMode
    
    // 自定义粉色
    private let customPink = Color(red: 219/255, green: 105/255, blue: 147/255)
    
    var body: some View {
        NavigationView {
            VStack(spacing: 20) {
                // 顶部图标
                Image(systemName: "rectangle.stack.fill")
                    .font(.system(size: 60))
                    .foregroundColor(customPink)
                    .padding(.top, 40)
                
                // 标题
                Text("添加小组件到桌面")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.black)
                
                // 说明文字
                VStack(alignment: .leading, spacing: 12) {
                    Text("1. 长按桌面空白处")
                        .font(.body)
                        .foregroundColor(.black)
                    
                    Text("2. 点击左上角「编辑」按钮")
                        .font(.body)
                        .foregroundColor(.black)
                    
                    Text("3. 搜索「美瞳提醒助手」")
                        .font(.body)
                        .foregroundColor(.black)
                    
                    Text("4. 选择「综合提醒」小组件")
                        .font(.body)
                        .foregroundColor(.black)
                    
                    Text("5. 点击「添加小组件」")
                        .font(.body)
                        .foregroundColor(.black)
                }
                .padding(.horizontal, 20)
                
                Spacer()
                
                // 底部按钮
                Button("我知道了") {
                    presentationMode.wrappedValue.dismiss()
                }
                .font(.headline)
                .fontWeight(.semibold)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(customPink)
                .cornerRadius(12)
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
            .navigationBarHidden(true)
        }
    }
}

#Preview {
    WidgetView(onDismiss: {})
} 
