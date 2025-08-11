import SwiftUI
import Photos

struct ImagePicker: UIViewControllerRepresentable {
    @Binding var image: UIImage?
    @Environment(\.presentationMode) var presentationMode
    
    func makeCoordinator() -> Coordinator { 
        Coordinator(self) 
    }
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.delegate = context.coordinator
        picker.sourceType = .photoLibrary
        picker.allowsEditing = true
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: ImagePicker
        
        init(_ parent: ImagePicker) { 
            self.parent = parent 
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            print("ImagePicker: didFinishPickingMediaWithInfo called")
            
            var selectedImage: UIImage?
            
            // 优先使用编辑后的图片，如果没有则使用原图
            if let editedImage = info[.editedImage] as? UIImage {
                selectedImage = editedImage
                print("ImagePicker: Using edited image")
            } else if let originalImage = info[.originalImage] as? UIImage {
                selectedImage = originalImage
                print("ImagePicker: Using original image")
            }
            
            if let image = selectedImage {
                print("ImagePicker: Setting image to parent")
                DispatchQueue.main.async {
                    self.parent.image = image
                    print("ImagePicker: Image set successfully")
                }
            }
            
            DispatchQueue.main.async {
                self.parent.presentationMode.wrappedValue.dismiss()
                print("ImagePicker: Dismissed")
            }
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            print("ImagePicker: Cancelled")
            DispatchQueue.main.async {
                self.parent.presentationMode.wrappedValue.dismiss()
            }
        }
    }
}

 