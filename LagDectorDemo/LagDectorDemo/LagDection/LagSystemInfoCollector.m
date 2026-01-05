//
//  LagSystemInfoCollector.m
//  LagDetection
//
//  系统信息收集器
//

#import "LagSystemInfoCollector.h"
#import "LagSystemInfo.h"
#import "LagMemoryUsage.h"
#import <UIKit/UIKit.h>
#import <mach/mach.h>
#import <mach/thread_info.h>
#import <mach/thread_act.h>

// 用于存储上次 CPU 采样数据
static double s_lastCPUUsage = 0.0;
static NSTimeInterval s_lastSampleTime = 0.0;
static double s_lastTotalCPUTime = 0.0;

@implementation LagSystemInfoCollector

+ (LagSystemInfo *)collect {
    NSString *deviceModel = [UIDevice currentDevice].model;
    NSString *systemVersion = [UIDevice currentDevice].systemVersion;
    LagMemoryUsage *memoryUsage = [self collectMemoryUsage];
    double cpuUsage = [self collectCPUUsage];
    
    return [[LagSystemInfo alloc] initWithDeviceModel:deviceModel
                                      systemVersion:systemVersion
                                        memoryUsage:memoryUsage
                                           cpuUsage:cpuUsage];
}

+ (LagMemoryUsage *)collectMemoryUsage {
    struct mach_task_basic_info info;
    mach_msg_type_number_t count = MACH_TASK_BASIC_INFO_COUNT;
    
    kern_return_t result = task_info(mach_task_self(),
                                    MACH_TASK_BASIC_INFO,
                                    (task_info_t)&info,
                                    &count);
    
    if (result == KERN_SUCCESS) {
        int64_t used = (int64_t)info.resident_size;
        int64_t total = (int64_t)[NSProcessInfo processInfo].physicalMemory;
        int64_t available = total - used;
        
        return [[LagMemoryUsage alloc] initWithUsed:used total:total available:available];
    }
    
    // 如果获取失败，返回默认值
    return [[LagMemoryUsage alloc] initWithUsed:0 total:0 available:0];
}

+ (double)collectCPUUsage {
    // 获取当前任务的所有线程
    thread_act_array_t threads;
    mach_msg_type_number_t threadCount = 0;
    kern_return_t kr = task_threads(mach_task_self(), &threads, &threadCount);
    
    if (kr != KERN_SUCCESS || threadCount == 0) {
        return 0.0;
    }
    
    // 计算所有线程的总 CPU 时间
    double totalCPUTime = 0.0;
    NSTimeInterval currentTime = [[NSDate date] timeIntervalSince1970];
    
    for (mach_msg_type_number_t i = 0; i < threadCount; i++) {
        thread_basic_info_data_t threadInfo;
        mach_msg_type_number_t threadInfoCount = THREAD_BASIC_INFO_COUNT;
        
        kr = thread_info(threads[i],
                        THREAD_BASIC_INFO,
                        (thread_info_t)&threadInfo,
                        &threadInfoCount);
        
        if (kr == KERN_SUCCESS) {
            // 计算线程的 CPU 时间（用户时间 + 系统时间）
            // time_value_t 结构：seconds 是秒数，microseconds 是微秒数（0-999999）
            double userTime = (double)threadInfo.user_time.seconds + (double)threadInfo.user_time.microseconds / 1000000.0;
            double systemTime = (double)threadInfo.system_time.seconds + (double)threadInfo.system_time.microseconds / 1000000.0;
            totalCPUTime += (userTime + systemTime);
        }
    }
    
    // 释放线程数组
    vm_deallocate(mach_task_self(), (vm_address_t)threads, threadCount * sizeof(thread_t));
    
    // 计算 CPU 使用率
    // CPU 使用率 = (CPU时间差值) / (实际时间差值)
    // 在多核 CPU 上，这个值可能会超过 1.0（表示使用了多个核心）
    double cpuUsage = 0.0;
    NSTimeInterval timeInterval = currentTime - s_lastSampleTime;
    
    if (s_lastSampleTime > 0 && timeInterval > 0.1) {
        // 计算 CPU 时间差值
        double cpuTimeDiff = totalCPUTime - s_lastTotalCPUTime;
        
        // 避免除零和负值
        if (timeInterval > 0 && cpuTimeDiff >= 0) {
            cpuUsage = cpuTimeDiff / timeInterval;
            
            // 限制在合理范围内（0.0 - 1.0，表示单核 0% - 100%）
            // 注意：在多核 CPU 上，如果进程使用了多个核心，值可能会超过 1.0
            // 这里限制在 1.0 表示单核的 100%，超过的部分会被截断
            cpuUsage = MAX(0.0, MIN(1.0, cpuUsage));
        } else {
            // 如果出现异常值，使用上次的值
            cpuUsage = s_lastCPUUsage;
        }
        
        // 更新上次的值
        s_lastCPUUsage = cpuUsage;
        s_lastTotalCPUTime = totalCPUTime;
        s_lastSampleTime = currentTime;
    } else {
        // 时间间隔太短，返回上次的值
        if (s_lastSampleTime == 0) {
            // 第一次调用，初始化
            s_lastTotalCPUTime = totalCPUTime;
            s_lastSampleTime = currentTime;
            cpuUsage = 0.0;
        } else {
            cpuUsage = s_lastCPUUsage;
        }
    }
    
    return cpuUsage;
}

@end

