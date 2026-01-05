//
//  LagDetector.h
//  LagDetection
//
//  iOS卡死检测工具 - 主线程监控核心类
//  特点：低侵入性、高性能、高精度、可追溯性、强兼容性
//

#import <Foundation/Foundation.h>
@class LagDetectionConfig;
@class LagInfo;
@class LagReporter;
@class LagDetector;

NS_ASSUME_NONNULL_BEGIN

/// 卡死检测结果回调
@protocol LagDetectorDelegate <NSObject>

@optional
/// 检测到卡死事件
- (void)lagDetector:(LagDetector *)detector didDetectLag:(LagInfo *)lagInfo;

/// 检测到帧率下降
- (void)lagDetector:(LagDetector *)detector didDetectLowFPS:(double)fps;

@end

/// 卡死检测器
@interface LagDetector : NSObject

/// 单例实例
+ (instancetype)shared;

/// 配置
@property (nonatomic, strong) LagDetectionConfig *config;

/// 代理
@property (nonatomic, weak, nullable) id<LagDetectorDelegate> delegate;

/// 是否启用
@property (nonatomic, readonly) BOOL isEnabled;

/// 启动检测
- (void)start;

/// 停止检测
- (void)stop;

/// 更新配置
- (void)updateConfig:(LagDetectionConfig *)config;

/// 手动触发检测（用于测试）
- (void)triggerDetection;

/// 获取报告器（用于导出报告）
- (nullable LagReporter *)getReporter;

@end

NS_ASSUME_NONNULL_END
