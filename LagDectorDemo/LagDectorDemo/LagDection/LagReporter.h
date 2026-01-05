//
//  LagReporter.h
//  LagDetection
//
//  卡死报告器 - 记录和保存检测结果
//

#import <Foundation/Foundation.h>
@class LagDetectionConfig;
@class LagInfo;

NS_ASSUME_NONNULL_BEGIN

/// 卡死报告器
@interface LagReporter : NSObject

- (instancetype)initWithConfig:(LagDetectionConfig *)config;

/// 报告卡死信息
- (void)reportLagInfo:(LagInfo *)lagInfo;

/// 获取所有报告
- (NSArray<LagInfo *> *)getAllReports;

/// 清除所有报告
- (void)clearReports;

/// 导出报告为JSON
- (nullable NSString *)exportReportsAsJSON;

@end

NS_ASSUME_NONNULL_END

