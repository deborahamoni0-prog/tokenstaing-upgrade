// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

abstract contract ERC20 {
    function transfer(address to, uint256 amount) external virtual returns (bool);
    function transferFrom(address from, address to, uint256 amount) external virtual returns (bool);
    function balanceOf(address account) external view virtual returns (uint256);
}
