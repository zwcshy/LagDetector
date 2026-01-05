//
//  LagDetectionExample.m
//  LagDetection
//
//  Objective-C 使用示例
//

#import "LagDetectionExample.h"

@implementation LagDetectionExample

- (void)setupLagDetection {
    // 1. 获取单例实例
    LagDetector *detector = [LagDetector shared];
    
    // 2. 设置代理
    detector.delegate = self;
    
    // 3. 选择配置（可选）
    // detector.config = [LagDetectionConfig defaultConfig];        // 默认配置
    // detector.config = [LagDetectionConfig performanceConfig];    // 高性能配置
    // detector.config = [LagDetectionConfig accuracyConfig];      // 高精度配置
    
    // 或者自定义配置
    LagDetectionConfig *customConfig = [LagDetectionConfig defaultConfig];
    customConfig.mainThreadBlockThreshold = 0.8;  // 800ms
    customConfig.lowFPSThreshold = 30.0;
    [detector updateConfig:customConfig];
    
    // 4. 启动检测
    [detector start];
}

- (void)stopLagDetection {
    [[LagDetector shared] stop];
}

#pragma mark - LagDetectorDelegate

- (void)lagDetector:(LagDetector *)detector didDetectLag:(LagInfo *)lagInfo {
    NSLog(@"检测到卡死:");
    NSLog(@"  开始时间: %@", lagInfo.timestamp);
    NSLog(@"  持续时间: %.2fs", lagInfo.duration);
    NSLog(@"  当前FPS: %.1f", lagInfo.currentFPS);
    NSLog(@"  设备: %@", lagInfo.systemInfo.deviceModel);
    NSLog(@"  系统版本: %@", lagInfo.systemInfo.systemVersion);
    NSLog(@"  内存使用: %.2f MB / %.2f MB (可用: %.2f MB)",
          lagInfo.systemInfo.memoryUsage.used / (1024.0 * 1024.0),
          lagInfo.systemInfo.memoryUsage.total / (1024.0 * 1024.0),
          lagInfo.systemInfo.memoryUsage.available / (1024.0 * 1024.0));
    NSLog(@"  CPU使用: %.2f%%", lagInfo.systemInfo.cpuUsage * 100.0);
    NSLog(@"  线程堆栈:\n%@", lagInfo.stackTraces);
    
    // 可以在这里上报到服务器、显示弹窗等
    // 例如：上报到APM系统
    // [self reportToAPM:lagInfo];
}

- (void)lagDetector:(LagDetector *)detector didDetectLowFPS:(double)fps {
    NSLog(@"检测到低帧率: %.1f FPS", fps);
    
    // 可以在这里进行性能优化提示
}

#pragma mark - 测试方法

- (void)triggerLag {
    [self triggerLagWithDuration:0.6];  // 默认 600ms，超过 500ms 阈值
}

- (void)triggerLagWithDuration:(NSTimeInterval)duration {
    NSLog(@"⚠️ 开始触发卡死测试，持续时间: %.2f 秒", duration);
    NSLog(@"⚠️ 注意：这将阻塞主线程，UI 会暂时无响应");
    
    NSDate *startTime = [NSDate date];
    NSTimeInterval elapsed = 0;
    
    // 执行耗时计算，模拟真实的卡死场景
    // 使用计算密集型操作来阻塞主线程
    NSTimeInterval lastLogTime = 0;
    while (elapsed < duration) {
        // 执行大量数学计算
        volatile double result = 0;
        for (int i = 0; i < 5000000; i++) {
            result += sqrt((double)i) * sin((double)i) + cos((double)i);
        }
        
        elapsed = [[NSDate date] timeIntervalSinceDate:startTime];
        
        // 每 0.1 秒输出一次进度（可选，避免日志过多）
        if (elapsed - lastLogTime >= 0.1) {
            NSLog(@"⏳ 卡死测试进行中... %.2f 秒 / %.2f 秒", elapsed, duration);
            lastLogTime = elapsed;
        }
    }
    
    elapsed = [[NSDate date] timeIntervalSinceDate:startTime];
    NSLog(@"✅ 卡死测试完成，实际耗时: %.2f 秒", elapsed);
    NSLog(@"✅ 如果配置正确，应该已经触发卡死检测回调");
}

@end


