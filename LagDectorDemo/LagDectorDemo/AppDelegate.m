//
//  AppDelegate.m
//  LagDectorDemo
//
//  Created by yangcong on 2026/1/5.
//

#import "AppDelegate.h"
#import "LagDetection.h"

@interface AppDelegate ()<LagDetectorDelegate>

@end

@implementation AppDelegate


- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    // Override point for customization after application launch.
    
    // 添加卡顿检测
    [LagDetector shared].delegate = self;
    LagDetectionConfig *customConfig = [LagDetectionConfig defaultConfig];
    [[LagDetector shared] updateConfig:customConfig];
    [[LagDetector shared] start];
    
    return YES;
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
    
    // 转换为字典用于日志上报
    NSDictionary *lagInfoDict = [lagInfo toDictionary];
    NSLog(@"卡死信息字典: %@", lagInfoDict);
}

#pragma mark - UISceneSession lifecycle


- (UISceneConfiguration *)application:(UIApplication *)application configurationForConnectingSceneSession:(UISceneSession *)connectingSceneSession options:(UISceneConnectionOptions *)options {
    // Called when a new scene session is being created.
    // Use this method to select a configuration to create the new scene with.
    return [[UISceneConfiguration alloc] initWithName:@"Default Configuration" sessionRole:connectingSceneSession.role];
}


- (void)application:(UIApplication *)application didDiscardSceneSessions:(NSSet<UISceneSession *> *)sceneSessions {
    // Called when the user discards a scene session.
    // If any sessions were discarded while the application was not running, this will be called shortly after application:didFinishLaunchingWithOptions.
    // Use this method to release any resources that were specific to the discarded scenes, as they will not return.
}


@end
