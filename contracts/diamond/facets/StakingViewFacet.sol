// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {LibStakingStorage} from "../libraries/LibStakingStorage.sol";

contract StakingViewFacet {
    function rewardPerToken() public view returns (uint256) {
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        if (s.totalStaked == 0) {
            return s.rewardPerTokenStored;
        }

        return s.rewardPerTokenStored + (((block.timestamp - s.lastUpdateTime) * s.rewardRate * 1e18) / s.totalStaked);
    }

    function earned(address account) public view returns (uint256) {
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        LibStakingStorage.UserInfo storage user = s.userInfo[account];
        uint256 rewardPerTokenValue = rewardPerToken();

        return user.pendingRewards + ((user.amount * (rewardPerTokenValue - user.rewardDebt)) / 1e18);
    }

    function getUserInfo(address user) external view returns (
        uint256 amount,
        uint256 pendingRewards,
        uint256 stakeTime,
        uint256 lastClaimTime,
        uint256 availableRewards
    ) {
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        LibStakingStorage.UserInfo storage info = s.userInfo[user];

        return (info.amount, info.pendingRewards, info.stakeTime, info.lastClaimTime, earned(user));
    }

    function canWithdrawWithoutPenalty(address user) external view returns (bool) {
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        LibStakingStorage.UserInfo storage info = s.userInfo[user];
        return block.timestamp >= info.stakeTime + s.lockPeriod;
    }

    function timeUntilUnlock(address user) external view returns (uint256) {
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        LibStakingStorage.UserInfo storage info = s.userInfo[user];

        if (block.timestamp >= info.stakeTime + s.lockPeriod) {
            return 0;
        }

        return (info.stakeTime + s.lockPeriod) - block.timestamp;
    }

    function stakingConfig() external view returns (
        address stakingToken,
        address rewardToken,
        uint256 rewardRate,
        uint256 lockPeriod,
        uint256 penaltyRate,
        uint256 totalStaked
    ) {
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        return (s.stakingToken, s.rewardToken, s.rewardRate, s.lockPeriod, s.penaltyRate, s.totalStaked);
    }
}
