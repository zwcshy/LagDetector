//
//  LagStackTraceCollector.h
//  LagDetection
//
//  堆栈追踪收集器 - 可追溯性支持（包含符号化处理）
//

#import <Foundation/Foundation.h>
@class LagDetectionConfig;

NS_ASSUME_NONNULL_BEGIN

/// 堆栈追踪收集器
@interface LagStackTraceCollector : NSObject

- (instancetype)initWithConfig:(LagDetectionConfig *)config;

- (void)start;
- (void)stop;

/// 收集当前线程的堆栈信息
- (NSArray<NSString *> *)collectStackTraces;

/// 收集主线程的堆栈信息（从其他线程调用）
- (NSArray<NSString *> *)collectMainThreadStackTraces;

/// 使用 Mach API 收集主线程堆栈（当主线程被阻塞时）
- (NSArray<NSString *> *)collectMainThreadStackUsingMach;

/// 格式化堆栈信息（符号化处理）
- (NSString *)formatStackTrace:(NSString *)stackTrace;

/// 美化堆栈输出
- (NSString *)beautifyStackTrace:(NSString *)stackTrace;

/// 提取关键堆栈帧（过滤系统框架，只保留应用代码）
- (NSArray<NSString *> *)extractKeyFrames:(NSString *)stackTrace;

@end

NS_ASSUME_NONNULL_END

