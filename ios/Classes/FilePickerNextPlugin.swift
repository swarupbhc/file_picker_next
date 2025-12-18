import Flutter
import UIKit
import UniformTypeIdentifiers

public class FilePickerNextPlugin: NSObject, FlutterPlugin, UIDocumentPickerDelegate {
    private var pendingResult: FlutterResult?
    private var pickerChannel: FlutterMethodChannel?
    private var downloadChannel: FlutterMethodChannel?
    
    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = FilePickerNextPlugin()
        
        instance.pickerChannel = FlutterMethodChannel(
            name: "com.swarupdev.file_picker_next/picker",
            binaryMessenger: registrar.messenger()
        )
        
        instance.downloadChannel = FlutterMethodChannel(
            name: "com.swarupdev.file_picker_next/download",
            binaryMessenger: registrar.messenger()
        )
        
        instance.pickerChannel?.setMethodCallHandler(instance.handlePickerCall)
        instance.downloadChannel?.setMethodCallHandler(instance.handleDownloadCall)
    }
    
    private func handlePickerCall(call: FlutterMethodCall, result: @escaping FlutterResult) {
        if call.method == "pickDocuments" {
            guard let args = call.arguments as? [String: Any] else {
                result(FlutterError(code: "INVALID_ARGS", message: "Invalid arguments", details: nil))
                return
            }
            
            let allowMultiple = args["allowMultiple"] as? Bool ?? false
            let allowedExtensions = args["allowedExtensions"] as? [String]
            pickDocuments(allowMultiple: allowMultiple, allowedExtensions: allowedExtensions, result: result)
        } else {
            result(FlutterMethodNotImplemented)
        }
    }
    
    private func handleDownloadCall(call: FlutterMethodCall, result: @escaping FlutterResult) {
        if call.method == "saveToDownloads" {
            guard let args = call.arguments as? [String: Any],
                  let fileName = args["fileName"] as? String,
                  let bytes = args["bytes"] as? FlutterStandardTypedData else {
                result(FlutterError(code: "INVALID_ARGS", message: "Invalid arguments", details: nil))
                return
            }
            
            let mimeType = args["mimeType"] as? String ?? "application/octet-stream"
            saveToDownloads(fileName: fileName, bytes: bytes.data, mimeType: mimeType, result: result)
        } else {
            result(FlutterMethodNotImplemented)
        }
    }
    
    private func pickDocuments(allowMultiple: Bool, allowedExtensions: [String]?, result: @escaping FlutterResult) {
        pendingResult = result
        
        var documentTypes: [UTType] = []
        
        if let extensions = allowedExtensions, !extensions.isEmpty {
            for ext in extensions {
                if let utType = getUTType(for: ext) {
                    documentTypes.append(utType)
                }
            }
        }
        
        // If no valid types found, use common document types
        if documentTypes.isEmpty {
            documentTypes = [.data, .pdf, .plainText, .audio, .image, .movie]
        }
        
        let documentPicker = UIDocumentPickerViewController(forOpeningContentTypes: documentTypes)
        documentPicker.delegate = self
        documentPicker.allowsMultipleSelection = allowMultiple
        documentPicker.modalPresentationStyle = .fullScreen
        
        if let rootViewController = UIApplication.shared.keyWindow?.rootViewController {
            rootViewController.present(documentPicker, animated: true, completion: nil)
        } else {
            result(FlutterError(code: "NO_CONTROLLER", message: "No root view controller", details: nil))
            pendingResult = nil
        }
    }
    
    private func getUTType(for extension: String) -> UTType? {
        switch `extension`.lowercased() {
        case "pdf":
            return .pdf
        case "txt":
            return .plainText
        case "png":
            return .png
        case "jpg", "jpeg":
            return .jpeg
        case "gif":
            return .gif
        case "mp3":
            return .mp3
        case "mp4":
            return .mpeg4Movie
        case "mov":
            return .movie
        case "zip":
            return .zip
        case "json":
            return .json
        case "xml":
            return .xml
        case "csv":
            return .commaSeparatedText
        case "doc", "docx":
            return UTType(filenameExtension: `extension`) ?? .data
        case "xls", "xlsx":
            return UTType(filenameExtension: `extension`) ?? .data
        case "ppt", "pptx":
            return UTType(filenameExtension: `extension`) ?? .data
        default:
            return UTType(filenameExtension: `extension`) ?? .data
        }
    }
    
    public func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        var files: [[String: Any]] = []
        
        for url in urls {
            guard url.startAccessingSecurityScopedResource() else {
                print("Failed to access security scoped resource for: \(url)")
                continue
            }
            defer { url.stopAccessingSecurityScopedResource() }
            
            do {
                let fileData = try Data(contentsOf: url)
                let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
                let fileSize = attributes[.size] as? Int ?? 0
                
                // Copy to temporary directory
                let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(url.lastPathComponent)
                
                // Remove existing file if it exists
                if FileManager.default.fileExists(atPath: tempURL.path) {
                    try FileManager.default.removeItem(at: tempURL)
                }
                
                try fileData.write(to: tempURL)
                
                let fileInfo: [String: Any] = [
                    "path": tempURL.path,
                    "name": url.lastPathComponent,
                    "size": fileSize,
                    "bytes": FlutterStandardTypedData(bytes: fileData)
                ]
                files.append(fileInfo)
            } catch {
                print("Error reading file: \(error.localizedDescription)")
            }
        }
        
        if files.isEmpty {
            pendingResult?(FlutterError(code: "NO_FILES", message: "No files could be read", details: nil))
        } else {
            pendingResult?(files)
        }
        pendingResult = nil
    }
    
    public func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
        pendingResult?(nil)
        pendingResult = nil
    }
    
    // MARK: - Download Methods
    
    private func saveToDownloads(fileName: String, bytes: Data, mimeType: String, result: @escaping FlutterResult) {
        do {
            // iOS doesn't have a public "Downloads" folder like Android
            // We'll save to Documents directory which is accessible via Files app
            let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let fileURL = documentsDirectory.appendingPathComponent(fileName)
            
            // Remove existing file if it exists
            if FileManager.default.fileExists(atPath: fileURL.path) {
                try FileManager.default.removeItem(at: fileURL)
            }
            
            // Write the file
            try bytes.write(to: fileURL)
            
            // Return the path
            result(fileURL.path)
        } catch {
            result(FlutterError(
                code: "SAVE_ERROR",
                message: "Failed to save file: \(error.localizedDescription)",
                details: nil
            ))
        }
    }
}
