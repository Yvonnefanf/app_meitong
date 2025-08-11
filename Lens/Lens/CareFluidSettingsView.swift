import SwiftUI

struct CareFluidSettingsView: View {
    @Binding var isPresented: Bool
    @State private var frequency: Int = 30 // 默认30天
    @State private var changeStartDate: Date = Date()
    var onSave: (CareFluidItem) -> Void
    
    let customPink = Color(red: 219/255, green: 105/255, blue: 147/255)
    
    var body: some View {
        VStack(spacing: 16) {
            // 标题
            HStack(spacing: 4) {
                Image("water")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 40, height: 40)
                    .foregroundColor(.blue)
                Text("护理液设置")
                    .font(.title3)
                    .fontWeight(.bold)
                    .foregroundColor(customPink)
            }
            .padding(.top, 8)
            
            // 更换周期设置
            VStack(alignment: .leading, spacing: 8) {
                Text("更换周期（天）")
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
            
            Spacer()
            
            // 按钮组
            HStack(spacing: 12) {
                Button(action: { isPresented = false }) {
                    Text("取消")
                        .font(.system(size: 14))
                        .fontWeight(.medium)
                        .foregroundColor(customPink.opacity(0.7))
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(customPink.opacity(0.1))
                        .cornerRadius(6)
                }
                
                Button(action: saveSettings) {
                    Text("保存")
                        .font(.system(size: 14))
                        .fontWeight(.medium)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                        .background(customPink)
                        .cornerRadius(6)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .frame(width: 320, height: 400)
        .background(Color.white)
        .cornerRadius(12)
        .shadow(color: Color.black.opacity(0.1), radius: 10, x: 0, y: 5)
    }
    
    private func saveSettings() {
        let careFluidItem = CareFluidItem(
            frequency: frequency,
            changeStartDate: changeStartDate
        )
        onSave(careFluidItem)
        isPresented = false
    }
} 
