//
//  ReleasesHistoryTableViewController.m
//  anixart-ios
//
//  Created by Toilettrauma on 11.06.2025.
//

#import <Foundation/Foundation.h>
#import "ReleasesHistoryTableViewController.h"
#import "ReleaseHistoryTableViewCells.h"
#import "StringCvt.h"
#import "TimeCvt.h"

@interface ReleasesHistoryTableViewController ()

@end

@implementation ReleasesHistoryTableViewController

-(UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)index withRelease:(anixart::Release::Ptr)release {
    ReleaseTableViewCell *cell = (ReleaseTableViewCell*)[super tableView:table cellForRowAtIndexPath:index withRelease:release];
    if (release && release->last_view_episode) {
        NSString *time = [NSDateFormatter localizedStringFromDate:anix_time_point_to_nsdate(release->last_view_date) dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterShortStyle];
        [cell showEpisode:TO_NSSTRING(release->last_view_episode->name) time:time];
    }
    return cell;
}
@end
