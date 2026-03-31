// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {ERC20} from "../../erc20.sol";
import {LibStakingStorage} from "../libraries/LibStakingStorage.sol";

contract StakingFacet {
    event Staked(address indexed user, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount, uint256 penalty);
    event RewardsClaimed(address indexed user, uint256 amount);
    event EmergencyWithdrawn(address indexed user, uint256 amount);

    modifier updateReward(address account) {
        _updateReward(account);
        _;
    }

    function stake(uint256 amount) external updateReward(msg.sender) {
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        require(amount > 0, "Cannot stake 0");

        require(ERC20(s.stakingToken).transferFrom(msg.sender, address(this), amount), "Transfer failed");

        LibStakingStorage.UserInfo storage user = s.userInfo[msg.sender];

        if (user.amount > 0) {
            uint256 pending = user.pendingRewards + ((user.amount * (s.rewardPerTokenStored - user.rewardDebt)) / 1e18);
            user.pendingRewards = pending;
        }

        user.amount += amount;
        user.stakeTime = block.timestamp;
        user.rewardDebt = s.rewardPerTokenStored;
        s.totalStaked += amount;

        emit Staked(msg.sender, amount);
    }

    function withdraw(uint256 amount) external updateReward(msg.sender) {
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        LibStakingStorage.UserInfo storage user = s.userInfo[msg.sender];

        require(user.amount >= amount, "Insufficient staked balance");
        require(amount > 0, "Cannot withdraw 0");

        uint256 penalty;
        if (block.timestamp < user.stakeTime + s.lockPeriod) {
            penalty = (amount * s.penaltyRate) / 10000;
        }

        uint256 withdrawAmount = amount - penalty;

        user.amount -= amount;
        user.rewardDebt = s.rewardPerTokenStored;
        s.totalStaked -= amount;

        require(ERC20(s.stakingToken).transfer(msg.sender, withdrawAmount), "Transfer failed");

        emit Withdrawn(msg.sender, withdrawAmount, penalty);
    }

    function claimRewards() external updateReward(msg.sender) {
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        LibStakingStorage.UserInfo storage user = s.userInfo[msg.sender];

        uint256 pending = _earned(msg.sender);
        require(pending > 0, "No rewards to claim");

        user.pendingRewards = 0;
        user.lastClaimTime = block.timestamp;
        user.rewardDebt = s.rewardPerTokenStored;

        require(ERC20(s.rewardToken).transfer(msg.sender, pending), "Reward transfer failed");

        emit RewardsClaimed(msg.sender, pending);
    }

    function emergencyWithdraw() external {
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        LibStakingStorage.UserInfo storage user = s.userInfo[msg.sender];
        uint256 amount = user.amount;

        require(amount > 0, "No stake to withdraw");

        uint256 penalty;
        if (block.timestamp < user.stakeTime + s.lockPeriod) {
            penalty = (amount * s.penaltyRate) / 10000;
        }

        uint256 withdrawAmount = amount - penalty;

        user.amount = 0;
        user.pendingRewards = 0;
        user.rewardDebt = s.rewardPerTokenStored;
        s.totalStaked -= amount;

        require(ERC20(s.stakingToken).transfer(msg.sender, withdrawAmount), "Transfer failed");

        emit EmergencyWithdrawn(msg.sender, withdrawAmount);
    }

    function _updateReward(address account) internal {
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        s.rewardPerTokenStored = _rewardPerToken();
        s.lastUpdateTime = block.timestamp;

        if (account != address(0)) {
            LibStakingStorage.UserInfo storage user = s.userInfo[account];
            user.pendingRewards = _earned(account);
            user.rewardDebt = s.rewardPerTokenStored;
        }
    }

    function _rewardPerToken() internal view returns (uint256) {
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        if (s.totalStaked == 0) {
            return s.rewardPerTokenStored;
        }

        return s.rewardPerTokenStored + (((block.timestamp - s.lastUpdateTime) * s.rewardRate * 1e18) / s.totalStaked);
    }

    function _earned(address account) internal view returns (uint256) {
        LibStakingStorage.Layout storage s = LibStakingStorage.layout();
        LibStakingStorage.UserInfo storage user = s.userInfo[account];
        uint256 rewardPerTokenValue = _rewardPerToken();

        return user.pendingRewards + ((user.amount * (rewardPerTokenValue - user.rewardDebt)) / 1e18);
    }
}
