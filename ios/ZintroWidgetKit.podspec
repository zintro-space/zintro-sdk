Pod::Spec.new do |s|
  s.name = 'ZintroWidgetKit'
  s.version = '1.0.0'
  s.summary = 'Native iOS host for the ZinTro support widget.'
  s.license = { :type => 'MIT', :file => 'LICENSE' }
  s.homepage = 'https://doc.zintro.space/widget-sdk'
  s.documentation_url = 'https://doc.zintro.space/widget-sdk'
  s.author = { 'ZinTro' => 'zintro@zintrust.com' }
  s.source = { :path => '.' }
  s.source_files = 'Sources/ZintroWidgetKit/**/*.swift'
  s.ios.deployment_target = '15.0'
  s.frameworks = 'UIKit', 'WebKit'
  s.dependency 'ZintroWidgetCore'
  s.swift_version = '5.9'
end
