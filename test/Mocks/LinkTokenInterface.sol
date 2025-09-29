// SPDX-License-Identifier:MIT

pragma solidity ^0.8.20;

interface LinkTokenInterface {
    function transfer(address to, uint256 value) external returns (bool success);
    function transferAndCall(address to, uint256 value, bytes calldata data) external returns (bool success);
    function balanceOf(address owner) external view returns (uint256 balance);
}
