// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC1155/ERC1155.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

contract FantasyCricketMarket is ERC1155, Ownable, ReentrancyGuard {
    uint256 public nextPlayerId;
    bool public paused = false;

    struct Player {
        string name;
        uint256 priceInWei;
        bool active;
    }

    mapping(uint256 => Player) public players;

    event PlayerAdded(uint256 indexed playerId, string name, uint256 price);
    event PriceUpdated(uint256 indexed playerId, uint256 oldPrice, uint256 newPrice);
    event PlayerStatusUpdated(uint256 indexed playerId, bool active);
    event Bought(address indexed user, uint256 indexed playerId, uint256 quantity, uint256 totalPaid);
    event Sold(address indexed user, uint256 indexed playerId, uint256 quantity, uint256 totalRefunded);
    event MarketPaused();
    event MarketResumed();

    modifier notPaused() {
        require(!paused, "Market is paused");
        _;
    }

    constructor() ERC1155("") Ownable(msg.sender){}

    // Admin Functions
    function addPlayer(string memory _name, uint256 _priceInWei) external onlyOwner {
        players[nextPlayerId] = Player(_name, _priceInWei, true);
        emit PlayerAdded(nextPlayerId, _name, _priceInWei);
        nextPlayerId++;
    }

    function updatePlayerPrice(uint256 _id, uint256 _newPriceInWei) external onlyOwner {
        require(players[_id].active, "Player not active");
        uint256 oldPrice = players[_id].priceInWei;
        players[_id].priceInWei = _newPriceInWei;
        emit PriceUpdated(_id, oldPrice, _newPriceInWei);
    }

    function disablePlayer(uint256 _id) external onlyOwner {
        players[_id].active = false;
        emit PlayerStatusUpdated(_id, false);
    }

    function enablePlayer(uint256 _id) external onlyOwner {
        players[_id].active = true;
        emit PlayerStatusUpdated(_id, true);
    }

    function pauseMarket() external onlyOwner {
        paused = true;
        emit MarketPaused();
    }

    function resumeMarket() external onlyOwner {
        paused = false;
        emit MarketResumed();
    }

    // Buy/Sell Functions
    function buyPlayerStock(uint256 _id, uint256 _quantity) external payable notPaused nonReentrant {
        require(players[_id].active, "Player not active");
        uint256 totalCost = players[_id].priceInWei * _quantity;
        require(msg.value >= totalCost, "Insufficient ETH sent");

        _mint(msg.sender, _id, _quantity, "");
        emit Bought(msg.sender, _id, _quantity, totalCost);

        if (msg.value > totalCost) {
            payable(msg.sender).transfer(msg.value - totalCost);
        }
    }

    function sellPlayerStock(uint256 _id, uint256 _quantity) external notPaused nonReentrant {
        require(balanceOf(msg.sender, _id) >= _quantity, "Not enough stock to sell");

        uint256 totalRefund = players[_id].priceInWei * _quantity;
        _burn(msg.sender, _id, _quantity);
        payable(msg.sender).transfer(totalRefund);

        emit Sold(msg.sender, _id, _quantity, totalRefund);
    }

    function buyBatch(uint256[] memory ids, uint256[] memory quantities) external payable notPaused nonReentrant {
        require(ids.length == quantities.length, "Mismatched input");
        uint256 totalCost = 0;

        for (uint i = 0; i < ids.length; i++) {
            require(players[ids[i]].active, "One or more players not active");
            totalCost += players[ids[i]].priceInWei * quantities[i];
        }

        require(msg.value >= totalCost, "Not enough ETH");
        _mintBatch(msg.sender, ids, quantities, "");

        if (msg.value > totalCost) {
            payable(msg.sender).transfer(msg.value - totalCost);
        }
    }

    function sellBatch(uint256[] memory ids, uint256[] memory quantities) external notPaused nonReentrant {
        require(ids.length == quantities.length, "Mismatched input");
        uint256 totalRefund = 0;

        for (uint i = 0; i < ids.length; i++) {
            require(balanceOf(msg.sender, ids[i]) >= quantities[i], "Not enough tokens");
            totalRefund += players[ids[i]].priceInWei * quantities[i];
        }

        _burnBatch(msg.sender, ids, quantities);
        payable(msg.sender).transfer(totalRefund);
    }

    // View Functions
    function getPlayer(uint256 _id) external view returns (string memory, uint256, bool) {
        Player memory p = players[_id];
        return (p.name, p.priceInWei, p.active);
    }

    function getContractBalance() external view returns (uint256) {
        return address(this).balance;
    }

    function withdrawAll() external onlyOwner {
        payable(owner()).transfer(address(this).balance);
    }
}