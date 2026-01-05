//
//  LagDetection.h
//  LagDetection
//
//  主头文件 - 导入所有需要的类
//

#import <Foundation/Foundation.h>

//! Project version number for LagDetection.
FOUNDATION_EXPORT double LagDetectionVersionNumber;

//! Project version string for LagDetection.
FOUNDATION_EXPORT const unsigned char LagDetectionVersionString[];

// 导入所有核心类
#import "LagDetector.h"
#import "LagDetectionConfig.h"
#import "LagInfo.h"
#import "LagSystemInfo.h"
#import "LagMemoryUsage.h"
#import "LagDetectionLevel.h"
#import "LagMainThreadMonitor.h"
#import "LagFPSMonitor.h"
#import "LagStackTraceCollector.h"
#import "LagSystemInfoCollector.h"
#import "LagReporter.h"

