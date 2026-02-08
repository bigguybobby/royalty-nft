// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title RoyaltyNFT — ERC721 + EIP-2981 with batch mint, reveal, and royalties
contract RoyaltyNFT {
    string public name;
    string public symbol;
    address public owner;

    uint256 public totalSupply;
    uint256 public maxSupply;
    uint256 public mintPrice;
    uint256 public maxPerTx;

    string public baseURI;
    string public hiddenURI;
    bool public revealed;
    bool public mintActive;

    // Royalty (EIP-2981)
    address public royaltyReceiver;
    uint256 public royaltyBps; // max 1000 = 10%

    mapping(uint256 => address) public ownerOf;
    mapping(address => uint256) public balanceOf;
    mapping(uint256 => address) public getApproved;
    mapping(address => mapping(address => bool)) public isApprovedForAll;

    event Transfer(address indexed from, address indexed to, uint256 indexed tokenId);
    event Approval(address indexed owner, address indexed approved, uint256 indexed tokenId);
    event ApprovalForAll(address indexed owner, address indexed operator, bool approved);

    modifier onlyOwner() { require(msg.sender == owner, "not owner"); _; }

    constructor(
        string memory _name, string memory _symbol, uint256 _maxSupply,
        uint256 _price, uint256 _maxPerTx, address _royaltyReceiver, uint256 _royaltyBps
    ) {
        require(bytes(_name).length > 0, "empty name");
        require(_maxSupply > 0, "zero supply");
        require(_royaltyBps <= 1000, "royalty too high");
        require(_royaltyReceiver != address(0), "zero receiver");

        name = _name;
        symbol = _symbol;
        maxSupply = _maxSupply;
        mintPrice = _price;
        maxPerTx = _maxPerTx > 0 ? _maxPerTx : 10;
        royaltyReceiver = _royaltyReceiver;
        royaltyBps = _royaltyBps;
        owner = msg.sender;
        hiddenURI = "ipfs://hidden/";
    }

    function mint(uint256 _count) external payable {
        require(mintActive, "mint closed");
        require(_count > 0 && _count <= maxPerTx, "invalid count");
        require(totalSupply + _count <= maxSupply, "exceeds supply");
        require(msg.value == mintPrice * _count, "wrong price");

        for (uint256 i; i < _count; i++) {
            uint256 id = totalSupply++;
            ownerOf[id] = msg.sender;
            emit Transfer(address(0), msg.sender, id);
        }
        balanceOf[msg.sender] += _count;
    }

    function tokenURI(uint256 _id) external view returns (string memory) {
        require(ownerOf[_id] != address(0), "nonexistent");
        if (!revealed) return hiddenURI;
        return string(abi.encodePacked(baseURI, _toString(_id)));
    }

    // ─── EIP-2981 ────────────────────────────────────────────────────
    function royaltyInfo(uint256, uint256 _salePrice) external view returns (address, uint256) {
        return (royaltyReceiver, (_salePrice * royaltyBps) / 10000);
    }

    // ─── ERC721 Transfers ────────────────────────────────────────────
    function transferFrom(address _from, address _to, uint256 _id) public {
        require(_to != address(0), "zero address");
        require(ownerOf[_id] == _from, "not owner");
        require(
            msg.sender == _from || msg.sender == getApproved[_id] || isApprovedForAll[_from][msg.sender],
            "not authorized"
        );
        ownerOf[_id] = _to;
        balanceOf[_from]--;
        balanceOf[_to]++;
        delete getApproved[_id];
        emit Transfer(_from, _to, _id);
    }

    function approve(address _to, uint256 _id) external {
        address tokenOwner = ownerOf[_id];
        require(msg.sender == tokenOwner || isApprovedForAll[tokenOwner][msg.sender], "not authorized");
        getApproved[_id] = _to;
        emit Approval(tokenOwner, _to, _id);
    }

    function setApprovalForAll(address _op, bool _approved) external {
        isApprovedForAll[msg.sender][_op] = _approved;
        emit ApprovalForAll(msg.sender, _op, _approved);
    }

    // ─── Admin ───────────────────────────────────────────────────────
    function setMintActive(bool _active) external onlyOwner { mintActive = _active; }
    function setBaseURI(string calldata _uri) external onlyOwner { baseURI = _uri; }
    function setHiddenURI(string calldata _uri) external onlyOwner { hiddenURI = _uri; }
    function reveal() external onlyOwner { revealed = true; }

    function setRoyalty(address _receiver, uint256 _bps) external onlyOwner {
        require(_receiver != address(0), "zero receiver");
        require(_bps <= 1000, "royalty too high");
        royaltyReceiver = _receiver;
        royaltyBps = _bps;
    }

    function withdraw() external onlyOwner {
        (bool ok,) = owner.call{value: address(this).balance}("");
        require(ok, "withdraw failed");
    }

    function supportsInterface(bytes4 id) external pure returns (bool) {
        return id == 0x80ac58cd || id == 0x2a55205a || id == 0x01ffc9a7; // ERC721, EIP-2981, ERC165
    }

    function _toString(uint256 v) internal pure returns (string memory) {
        if (v == 0) return "0";
        uint256 t = v;
        uint256 len;
        while (t != 0) { len++; t /= 10; }
        bytes memory b = new bytes(len);
        while (v != 0) { b[--len] = bytes1(uint8(48 + v % 10)); v /= 10; }
        return string(b);
    }
}
