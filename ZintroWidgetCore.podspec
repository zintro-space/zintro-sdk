Pod::Spec.new do |s|
  s.name = 'ZintroWidgetCore'
  s.version = '1.1.1'
  s.summary = 'Platform-independent types for the ZinTro support widget SDK.'
  s.license = { :type => 'MIT', :file => 'LICENSE' }
  s.homepage = 'https://doc.zintro.space/widget-sdk'
  s.documentation_url = 'https://doc.zintro.space/widget-sdk'
  s.author = { 'ZinTro' => 'zintro@zintrust.com' }
  s.source = { :git => 'https://github.com/zintro-space/zintro-sdk.git', :tag => "v#{s.version}" }
  s.source_files = 'ios/Sources/ZintroWidgetCore/**/*.swift'
  s.ios.deployment_target = '15.0'
  s.swift_version = '5.9'
end
