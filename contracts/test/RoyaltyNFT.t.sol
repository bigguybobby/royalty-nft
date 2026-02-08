// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/RoyaltyNFT.sol";

contract RoyaltyNFTTest is Test {
    RoyaltyNFT nft;
    address alice = makeAddr("alice");
    address bob = makeAddr("bob");
    address artist = makeAddr("artist");

    function setUp() public {
        nft = new RoyaltyNFT("CoolNFT", "COOL", 100, 0.01 ether, 5, artist, 500);
        nft.setMintActive(true);
        vm.deal(alice, 10 ether);
        vm.deal(bob, 10 ether);
    }

    // ─── Constructor ─────────────────────────────────────────────────
    function test_constructor() public view {
        assertEq(nft.name(), "CoolNFT");
        assertEq(nft.maxSupply(), 100);
        assertEq(nft.royaltyBps(), 500);
        assertEq(nft.royaltyReceiver(), artist);
    }

    function test_constructor_emptyName() public {
        vm.expectRevert(bytes("empty name"));
        new RoyaltyNFT("", "X", 100, 0, 5, artist, 500);
    }

    function test_constructor_zeroSupply() public {
        vm.expectRevert(bytes("zero supply"));
        new RoyaltyNFT("X", "X", 0, 0, 5, artist, 500);
    }

    function test_constructor_royaltyTooHigh() public {
        vm.expectRevert(bytes("royalty too high"));
        new RoyaltyNFT("X", "X", 100, 0, 5, artist, 1001);
    }

    function test_constructor_zeroReceiver() public {
        vm.expectRevert(bytes("zero receiver"));
        new RoyaltyNFT("X", "X", 100, 0, 5, address(0), 500);
    }

    // ─── Mint ────────────────────────────────────────────────────────
    function test_mint() public {
        vm.prank(alice);
        nft.mint{value: 0.01 ether}(1);
        assertEq(nft.ownerOf(0), alice);
        assertEq(nft.balanceOf(alice), 1);
        assertEq(nft.totalSupply(), 1);
    }

    function test_mintBatch() public {
        vm.prank(alice);
        nft.mint{value: 0.05 ether}(5);
        assertEq(nft.balanceOf(alice), 5);
        assertEq(nft.totalSupply(), 5);
    }

    function test_mint_closed() public {
        nft.setMintActive(false);
        vm.prank(alice);
        vm.expectRevert(bytes("mint closed"));
        nft.mint{value: 0.01 ether}(1);
    }

    function test_mint_invalidCount() public {
        vm.prank(alice);
        vm.expectRevert(bytes("invalid count"));
        nft.mint(0);
    }

    function test_mint_exceedsMax() public {
        vm.prank(alice);
        vm.expectRevert(bytes("invalid count"));
        nft.mint{value: 0.06 ether}(6);
    }

    function test_mint_wrongPrice() public {
        vm.prank(alice);
        vm.expectRevert(bytes("wrong price"));
        nft.mint{value: 0.005 ether}(1);
    }

    function test_mint_exceedsSupply() public {
        RoyaltyNFT small = new RoyaltyNFT("S", "S", 2, 0, 5, artist, 500);
        small.setMintActive(true);
        small.mint(2);
        vm.expectRevert(bytes("exceeds supply"));
        small.mint(1);
    }

    // ─── Token URI ───────────────────────────────────────────────────
    function test_tokenURI_hidden() public {
        vm.prank(alice);
        nft.mint{value: 0.01 ether}(1);
        assertEq(nft.tokenURI(0), "ipfs://hidden/");
    }

    function test_tokenURI_revealed() public {
        vm.prank(alice);
        nft.mint{value: 0.01 ether}(1);
        nft.setBaseURI("ipfs://abc/");
        nft.reveal();
        assertEq(nft.tokenURI(0), "ipfs://abc/0");
    }

    function test_tokenURI_nonexistent() public {
        vm.expectRevert(bytes("nonexistent"));
        nft.tokenURI(99);
    }

    // ─── EIP-2981 Royalty ────────────────────────────────────────────
    function test_royaltyInfo() public view {
        (address receiver, uint256 amount) = nft.royaltyInfo(0, 1 ether);
        assertEq(receiver, artist);
        assertEq(amount, 0.05 ether); // 5%
    }

    // ─── Transfer ────────────────────────────────────────────────────
    function test_transfer() public {
        vm.prank(alice);
        nft.mint{value: 0.01 ether}(1);
        vm.prank(alice);
        nft.transferFrom(alice, bob, 0);
        assertEq(nft.ownerOf(0), bob);
    }

    function test_transfer_notAuthorized() public {
        vm.prank(alice);
        nft.mint{value: 0.01 ether}(1);
        vm.prank(bob);
        vm.expectRevert(bytes("not authorized"));
        nft.transferFrom(alice, bob, 0);
    }

    function test_transfer_approved() public {
        vm.prank(alice);
        nft.mint{value: 0.01 ether}(1);
        vm.prank(alice);
        nft.approve(bob, 0);
        vm.prank(bob);
        nft.transferFrom(alice, bob, 0);
        assertEq(nft.ownerOf(0), bob);
    }

    function test_transfer_approvalForAll() public {
        vm.prank(alice);
        nft.mint{value: 0.01 ether}(1);
        vm.prank(alice);
        nft.setApprovalForAll(bob, true);
        vm.prank(bob);
        nft.transferFrom(alice, bob, 0);
    }

    function test_transfer_zeroAddress() public {
        vm.prank(alice);
        nft.mint{value: 0.01 ether}(1);
        vm.prank(alice);
        vm.expectRevert(bytes("zero address"));
        nft.transferFrom(alice, address(0), 0);
    }

    // ─── Admin ───────────────────────────────────────────────────────
    function test_withdraw() public {
        vm.prank(alice);
        nft.mint{value: 0.05 ether}(5);
        uint256 bal = address(this).balance;
        nft.withdraw();
        assertEq(address(this).balance, bal + 0.05 ether);
    }

    function test_setRoyalty() public {
        nft.setRoyalty(bob, 250);
        assertEq(nft.royaltyReceiver(), bob);
        assertEq(nft.royaltyBps(), 250);
    }

    function test_setRoyalty_tooHigh() public {
        vm.expectRevert(bytes("royalty too high"));
        nft.setRoyalty(bob, 1001);
    }

    function test_supportsInterface() public view {
        assertTrue(nft.supportsInterface(0x80ac58cd)); // ERC721
        assertTrue(nft.supportsInterface(0x2a55205a)); // EIP-2981
        assertTrue(nft.supportsInterface(0x01ffc9a7)); // ERC165
    }

    receive() external payable {}
}
