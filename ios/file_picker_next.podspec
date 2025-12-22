#
# To learn more about a Podspec see http://guides.cocoapods.org/syntax/podspec.html.
# Run `pod lib lint file_picker_next.podspec` to validate before publishing.
#
Pod::Spec.new do |s|
  s.name             = 'file_picker_next'
  s.version          = '0.1.2'
  s.summary          = 'A Flutter plugin for picking files that complies with Google Play\'s Photo and Video Permissions policy.'
  s.description      = <<-DESC
A Flutter plugin for picking files that fully complies with Google Play's Photo and Video Permissions policy.
Uses Storage Access Framework on Android and UIDocumentPickerViewController on iOS.
                       DESC
  s.homepage         = 'https://github.com/swarupbhc/file_picker_next'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Swarup Bhanja Chowdhury' => 'swarup@duck.com' }
  s.source           = { :path => '.' }
  s.source_files = 'Classes/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end

