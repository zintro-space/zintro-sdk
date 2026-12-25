Pod::Spec.new do |s|
  s.name = 'ZintroWidgetKit'
  s.version = '1.1.2'
  s.summary = 'Native iOS host for the ZinTro support widget.'
  s.license = { :type => 'MIT', :file => 'LICENSE' }
  s.homepage = 'https://doc.zintro.space/widget-sdk'
  s.documentation_url = 'https://doc.zintro.space/widget-sdk'
  s.author = { 'ZinTro' => 'zintro@zintrust.com' }
  s.source = { :git => 'https://github.com/zintro-space/zintro-sdk.git', :tag => "v#{s.version}" }
  s.source_files = 'ios/Sources/ZintroWidgetKit/**/*.swift'
  s.ios.deployment_target = '15.0'
  s.frameworks = 'AVFoundation', 'UIKit', 'WebKit'
  s.dependency 'ZintroWidgetCore', s.version.to_s
  s.swift_version = '5.9'
end
