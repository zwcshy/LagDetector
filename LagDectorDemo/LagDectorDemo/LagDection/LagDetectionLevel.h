//
//  LogLevel.h
//  LagDetection
//
//  日志级别
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 日志级别
typedef NS_ENUM(NSInteger, LagDetectionLevel) {
    LagDetectionLevelDebug = 0,
    LagDetectionLevelInfo = 1,
    LagDetectionLevelWarning = 2,
    LagDetectionLevelError = 3
};

NS_ASSUME_NONNULL_END

