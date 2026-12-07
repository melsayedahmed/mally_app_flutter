# The same plugin for apps built with CocoaPods instead of Swift Package Manager.
Pod::Spec.new do |s|
  s.name             = 'mally_vault'
  s.version          = '0.1.0'
  s.summary          = "Mally's encrypted offline copy (iOS: AES-256-GCM, key in the Keychain)."
  s.description      = "Mally's encrypted offline copy. Part of the Mally app, not published."
  s.homepage         = 'https://mally-finance.com'
  s.license          = { :type => 'Proprietary' }
  s.author           = { 'Mally' => 'support@mally-finance.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'mally_vault/Sources/mally_vault/**/*.swift'
  s.resource_bundles = { 'mally_vault_privacy' => ['mally_vault/Sources/mally_vault/PrivacyInfo.xcprivacy'] }
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end
