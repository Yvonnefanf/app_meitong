import SwiftUI
import Foundation

struct TimeSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var timeSettings = TimeSettings.shared
    @State private var showingResetAlert = false
    @State private var isAnyFieldFocused = false
    
    // 自定义粉色
    private let customPink = Color(red: 219/255, green: 105/255, blue: 147/255)
    
    var body: some View {
        NavigationView {
            VStack {
                ScrollView {
                    VStack(spacing: 10) {
                        // 美瞳类型设置列表
                        ForEach(LensType.allCases, id: \.self) { type in
                            TimeSettingRow(
                                type: type,
                                currentDays: timeSettings.getDays(for: type),
                                defaultDays: type.defaultDays,
                                onUpdate: { newDays in
                                    timeSettings.setDays(for: type, days: newDays)
                                },
                                onReset: {
                                    timeSettings.resetToDefault(for: type)
                                },
                                onFocusChange: { isFocused in
                                    isAnyFieldFocused = isFocused
                                }
                            )
                        }
                        
                        resetButton
                    }
                    .padding(.horizontal)
                    .padding(.bottom)
                    .padding(.top, 8)
                }
                .background(Color.white)
                .onTapGesture {
                    // 点击空白区域收起键盘
                    hideKeyboard()
                }
            }
            .navigationTitle("美瞳使用时长")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                    .foregroundColor(customPink)
                }
            }
        }
        .accentColor(customPink)
        .alert("重置所有设置", isPresented: $showingResetAlert) {
            Button("取消", role: .cancel) { }
            Button("重置", role: .destructive) {
                timeSettings.resetAllToDefault()
            }
        } message: {
            Text("确定要将所有美瞳类型的使用时长重置为默认值吗？")
        }
    }
    
    private var resetButton: some View {
        Button(action: { showingResetAlert = true }) {
            HStack {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 14))
                Text("重置所有设置")
                    .font(.system(size: 14))
                    .fontWeight(.medium)
            }
            .foregroundColor(customPink)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(customPink.opacity(0.1))
            .cornerRadius(10)
        }
        .padding(.top, 12)
    }
    
    private func hideKeyboard() {
        // 发送通知收起键盘
        NotificationCenter.default.post(name: NSNotification.Name("HideKeyboard"), object: nil)
    }
}

struct TimeSettingRow: View {
    let type: LensType
    let currentDays: Double
    let defaultDays: Double
    let onUpdate: (Double) -> Void
    let onReset: () -> Void
    let onFocusChange: (Bool) -> Void
    
    @State private var inputText = ""
    @State private var isEditing = false
    @FocusState private var isTextFieldFocused: Bool
    
    // 自定义粉色
    private let customPink = Color(red: 219/255, green: 105/255, blue: 147/255)
    
    private var displayText: String {
        if currentDays < 1 {
            let hours = Int(currentDays * 24)
            return "\(hours) 小时"
        } else {
            let days = currentDays
            if days == floor(days) {
                return "\(Int(days)) 天"
            } else {
                return String(format: "%.1f 天", days)
            }
        }
    }
    
    private var isDefault: Bool {
        abs(currentDays - defaultDays) < 0.01
    }
    
    private var minusButtonColor: Color {
        currentDays <= getMinValue() ? customPink.opacity(0.3) : customPink
    }
    
    private var plusButtonColor: Color {
        currentDays >= getMaxValue() ? customPink.opacity(0.3) : customPink
    }
    
    private var isMinusButtonDisabled: Bool {
        currentDays <= getMinValue()
    }
    
    private var isPlusButtonDisabled: Bool {
        currentDays >= getMaxValue()
    }
    
    var body: some View {
        HStack {
            typeLabel
            Spacer()
            inputSection
            Spacer()
            adjustmentButtons
            resetButton
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color.white)
        .cornerRadius(12)
        .overlay(borderOverlay)
        .shadow(color: customPink.opacity(0.1), radius: 4, x: 0, y: 2)
        .onChange(of: isEditing) { newValue in
            onFocusChange(newValue)
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("HideKeyboard"))) { _ in
            if isEditing {
                isTextFieldFocused = false
            }
        }
    }
    
    private var typeLabel: some View {
        Text(type.rawValue)
            .font(.subheadline)
            .fontWeight(.medium)
            .foregroundColor(customPink.opacity(0.9))
            .frame(width: 70, alignment: .leading)
    }
    
    private var inputSection: some View {
        Group {
            if isEditing {
                editingTextField
            } else {
                displayButton
            }
        }
    }
    
    private var editingTextField: some View {
        TextField(getInputPlaceholder(), text: $inputText)
            .focused($isTextFieldFocused)
            .keyboardType(type == .daily ? .decimalPad : .numberPad)
            .font(.subheadline.weight(.semibold))
            .foregroundColor(customPink)
            .frame(width: 60, alignment: .center)
            .padding(.vertical, 4)
            .background(customPink.opacity(0.2))
            .cornerRadius(6)
            .onSubmit {
                handleInputSubmit()
            }
            .onChange(of: isTextFieldFocused) { focused in
                if !focused {
                    handleInputSubmit()
                }
            }
    }
    
    private var displayButton: some View {
        Button(action: {
            prepareInput()
            isEditing = true
            isTextFieldFocused = true
        }) {
            Text(displayText)
                .font(.subheadline.weight(.semibold))
                .foregroundColor(customPink)
                .frame(width: 60, alignment: .center)
                .padding(.vertical, 4)
                .background(customPink.opacity(0.1))
                .cornerRadius(6)
        }
    }
    
    private var adjustmentButtons: some View {
        HStack(spacing: 8) {
            minusButton
            plusButton
        }
    }
    
    private var minusButton: some View {
        Button(action: {
            let newValue = max(getMinValue(), currentDays - getStepValue())
            onUpdate(newValue)
        }) {
            Image(systemName: "minus.circle.fill")
                .font(.system(size: 20))
                .foregroundColor(minusButtonColor)
        }
        .disabled(isMinusButtonDisabled)
    }
    
    private var plusButton: some View {
        Button(action: {
            let newValue = min(getMaxValue(), currentDays + getStepValue())
            onUpdate(newValue)
        }) {
            Image(systemName: "plus.circle.fill")
                .font(.system(size: 20))
                .foregroundColor(plusButtonColor)
        }
        .disabled(isPlusButtonDisabled)
    }
    
    private var resetButton: some View {
        Group {
            if !isDefault {
                Button(action: onReset) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 16))
                        .foregroundColor(customPink.opacity(0.6))
                }
            } else {
                Spacer()
                    .frame(width: 16)
            }
        }
    }
    
    private var borderOverlay: some View {
        RoundedRectangle(cornerRadius: 12)
            .stroke(customPink.opacity(0.2), lineWidth: 1)
    }
    
    private func prepareInput() {
        if currentDays < 1 {
            // 小于1天的显示小时数
            let hours = Int(currentDays * 24)
            inputText = "\(hours)"
        } else {
            // 大于等于1天的显示天数
            if currentDays == floor(currentDays) {
                inputText = "\(Int(currentDays))"
            } else {
                inputText = String(format: "%.1f", currentDays)
            }
        }
    }
    
    private func handleInputSubmit() {
        guard let inputValue = Double(inputText), inputValue >= 0 else {
            // 输入无效，恢复原来的值
            isEditing = false
            return
        }
        
        let newValue: Double
        if type == .daily {
            // 日抛输入的是小时数
            newValue = inputValue / 24
        } else {
            // 其他类型输入的是天数
            newValue = inputValue
        }
        
        // 确保在合理范围内
        let clampedValue = max(getMinValue(), min(getMaxValue(), newValue))
        onUpdate(clampedValue)
        isEditing = false
    }
    
    private func getInputPlaceholder() -> String {
        if type == .daily {
            return "小时"
        } else {
            return "天数"
        }
    }
    
    private func formatDays(_ days: Double) -> String {
        if days < 1 {
            let hours = Int(days * 24)
            return "\(hours) 小时"
        } else {
            if days == floor(days) {
                return "\(Int(days)) 天"
            } else {
                return String(format: "%.1f 天", days)
            }
        }
    }
    
    private func getStepValue() -> Double {
        switch type {
        case .daily:
            return 1.0 / 24 // 1小时步长
        case .weekly, .biweekly:
            return 0.5 // 0.5天步长
        default:
            return 1.0 // 1天步长
        }
    }
    
    private func getMinValue() -> Double {
        return 0.0 // 最小值为0
    }
    
    private func getMaxValue() -> Double {
        switch type {
        case .daily:
            return 1.0 // 最多24小时 = 1天
        case .weekly:
            return 7.0 // 最多7天
        case .biweekly:
            return 14.0 // 最多14天
        case .monthly:
            return 30.0 // 最多30天
        case .quarterly:
            return 90.0 // 最多90天
        case .halfYearly:
            return 180.0 // 最多180天
        case .yearly:
            return 365.0 // 最多365天
        default:
            return 365.0
        }
    }
}

#Preview {
    TimeSettingsView()
} 
