// SPDX-License-Identifier: GPL-3.0
//
//                                             :+#####%%%%%%%%%%%%%%+
//                                         .-*@@@%+.:+%@@@@@%%#***%@@%=
//                                     :=*%@@@#=.      :#@@%       *@@@%=
//                       .-+*%@%*-.:+%@@@@@@+.     -*+:  .=#.       :%@@@%-
//                   :=*@@@@%%@@@@@@@@@%@@@-   .=#@@@%@%=             =@@@@#.
//             -=+#%@@%#*=:.  :%@@@@%.   -*@@#*@@@@@@@#=:-              *@@@@+
//            =@@%=:.     :=:   *@@@@@%#-   =%*%@@@@#+-.        =+       :%@@@%-
//           -@@%.     .+@@@     =+=-.         @@#-           +@@@%-       =@@@@%:
//          :@@@.    .+@@#%:                   :    .=*=-::.-%@@@+*@@=       +@@@@#.
//          %@@:    +@%%*                         =%@@@@@@@@@@@#.  .*@%-       +@@@@*.
//         #@@=                                .+@@@@%:=*@@@@@-      :%@%:      .*@@@@+
//        *@@*                                +@@@#-@@%-:%@@*          +@@#.      :%@@@@-
//       -@@%           .:-=++*##%%%@@@@@@@@@@@@*. :@+.@@@%:            .#@@+       =@@@@#:
//      .@@@*-+*#%%%@@@@@@@@@@@@@@@@%%#**@@%@@@.   *@=*@@#                :#@%=      .#@@@@#-
//      -%@@@@@@@@@@@@@@@*+==-:-@@@=    *@# .#@*-=*@@@@%=                 -%@@@*       =@@@@@%-
//         -+%@@@#.   %@%%=   -@@:+@: -@@*    *@@*-::                   -%@@%=.         .*@@@@@#
//            *@@@*  +@* *@@##@@-  #@*@@+    -@@=          .         :+@@@#:           .-+@@@%+-
//             +@@@%*@@:..=@@@@*   .@@@*   .#@#.       .=+-       .=%@@@*.         :+#@@@@*=:
//              =@@@@%@@@@@@@@@@@@@@@@@@@@@@%-      :+#*.       :*@@@%=.       .=#@@@@%+:
//               .%@@=                 .....    .=#@@+.       .#@@@*:       -*%@@@@%+.
//                 +@@#+===---:::...         .=%@@*-         +@@@+.      -*@@@@@%+.
//                  -@@@@@@@@@@@@@@@@@@@@@@%@@@@=          -@@@+      -#@@@@@#=.
//                    ..:::---===+++***###%%%@@@#-       .#@@+     -*@@@@@#=.
//                                           @@@@@@+.   +@@*.   .+@@@@@%=.
//                                          -@@@@@=   =@@%:   -#@@@@%+.
//                                          +@@@@@. =@@@=  .+@@@@@*:
//                                          #@@@@#:%@@#. :*@@@@#-
//                                          @@@@@%@@@= :#@@@@+.
//                                         :@@@@@@@#.:#@@@%-
//                                         +@@@@@@-.*@@@*:
//                                         #@@@@#.=@@@+.
//                                         @@@@+-%@%=
//                                        :@@@#%@%=
//                                        +@@@@%-
//                                        :#%%=
//

pragma solidity 0.8.17;

import { IClaimIssuer } from "@onchain-id/solidity/contracts/interface/IClaimIssuer.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";

contract TrustedIssuersRegistryTest is TREXSuiteTest {

    /// @dev Mirror ITrustedIssuersRegistry: solc 0.8.17 cannot emit an event through its interface name.
    event TrustedIssuerRemoved(IClaimIssuer indexed trustedIssuer);
    event ClaimTopicsUpdated(IClaimIssuer indexed trustedIssuer, uint256[] claimTopics);

    // ----- addTrustedIssuer -----

    function test_addTrustedIssuer_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trustedIssuersRegistry.addTrustedIssuer(IClaimIssuer(anotherWallet), _uintArray(10));
    }

    function test_addTrustedIssuer_RevertWhen_IssuerIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        trustedIssuersRegistry.addTrustedIssuer(IClaimIssuer(address(0)), _uintArray(10));
    }

    function test_addTrustedIssuer_RevertWhen_IssuerIsAlreadyTrusted() public {
        uint256[] memory claimTopics = trustedIssuersRegistry.getTrustedIssuerClaimTopics(claimIssuerContract);

        vm.prank(deployer);
        vm.expectRevert(bytes("trusted Issuer already exists"));
        trustedIssuersRegistry.addTrustedIssuer(claimIssuerContract, claimTopics);
    }

    function test_addTrustedIssuer_RevertWhen_ClaimTopicsAreEmpty() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("trusted claim topics cannot be empty"));
        trustedIssuersRegistry.addTrustedIssuer(IClaimIssuer(deployer), new uint256[](0));
    }

    function test_addTrustedIssuer_RevertWhen_MoreThanFifteenClaimTopics() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("cannot have more than 15 claim topics"));
        trustedIssuersRegistry.addTrustedIssuer(IClaimIssuer(deployer), _sequence(16));
    }

    /// @dev The suite already trusts its ClaimIssuer, so 49 more issuers reach the limit of 50.
    function test_addTrustedIssuer_RevertWhen_FiftyIssuersAreAlreadyTrusted() public {
        vm.startPrank(deployer);
        for (uint256 i = 0; i < 49; ++i) {
            address issuer = makeAddr(string.concat("trustedIssuer", vm.toString(i)));
            trustedIssuersRegistry.addTrustedIssuer(IClaimIssuer(issuer), _uintArray(10));
        }

        vm.expectRevert(bytes("cannot have more than 50 trusted issuers"));
        trustedIssuersRegistry.addTrustedIssuer(IClaimIssuer(deployer), _uintArray(10));
        vm.stopPrank();
    }

    // ----- removeTrustedIssuer -----

    function test_removeTrustedIssuer_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trustedIssuersRegistry.removeTrustedIssuer(IClaimIssuer(anotherWallet));
    }

    function test_removeTrustedIssuer_RevertWhen_IssuerIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        trustedIssuersRegistry.removeTrustedIssuer(IClaimIssuer(address(0)));
    }

    function test_removeTrustedIssuer_RevertWhen_IssuerIsNotTrusted() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("NOT a trusted issuer"));
        trustedIssuersRegistry.removeTrustedIssuer(IClaimIssuer(deployer));
    }

    function test_removeTrustedIssuer_RemovesTheIssuerFromTheTrustedList() public {
        vm.startPrank(deployer);
        trustedIssuersRegistry.addTrustedIssuer(IClaimIssuer(bobWallet), _uintArray(66, 100, 10));
        trustedIssuersRegistry.addTrustedIssuer(IClaimIssuer(anotherWallet), _uintArray(10, 42));
        trustedIssuersRegistry.addTrustedIssuer(IClaimIssuer(charlieWallet), _uintArray(42, 66, 10));
        vm.stopPrank();

        assertTrue(trustedIssuersRegistry.isTrustedIssuer(anotherWallet), "issuer should be trusted before removal");

        vm.expectEmit(address(trustedIssuersRegistry));
        emit TrustedIssuerRemoved(IClaimIssuer(anotherWallet));
        vm.prank(deployer);
        trustedIssuersRegistry.removeTrustedIssuer(IClaimIssuer(anotherWallet));

        assertFalse(trustedIssuersRegistry.isTrustedIssuer(anotherWallet), "issuer should no longer be trusted");
        IClaimIssuer[] memory trustedIssuers = trustedIssuersRegistry.getTrustedIssuers();
        assertEq(trustedIssuers.length, 3, "three issuers should remain");
        assertEq(address(trustedIssuers[0]), address(claimIssuerContract), "first issuer");
        assertEq(address(trustedIssuers[1]), bobWallet, "second issuer");
        assertEq(address(trustedIssuers[2]), charlieWallet, "the last issuer should take the removed slot");
    }

    // ----- updateIssuerClaimTopics -----

    function test_updateIssuerClaimTopics_RevertWhen_SenderIsNotTheOwner() public {
        vm.prank(anotherWallet);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        trustedIssuersRegistry.updateIssuerClaimTopics(IClaimIssuer(anotherWallet), _uintArray(10));
    }

    function test_updateIssuerClaimTopics_RevertWhen_IssuerIsTheZeroAddress() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("invalid argument - zero address"));
        trustedIssuersRegistry.updateIssuerClaimTopics(IClaimIssuer(address(0)), _uintArray(10));
    }

    function test_updateIssuerClaimTopics_RevertWhen_IssuerIsNotTrusted() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("NOT a trusted issuer"));
        trustedIssuersRegistry.updateIssuerClaimTopics(IClaimIssuer(deployer), _uintArray(10));
    }

    function test_updateIssuerClaimTopics_RevertWhen_MoreThanFifteenClaimTopics() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("cannot have more than 15 claim topics"));
        trustedIssuersRegistry.updateIssuerClaimTopics(claimIssuerContract, _sequence(16));
    }

    function test_updateIssuerClaimTopics_RevertWhen_ClaimTopicsAreEmpty() public {
        vm.prank(deployer);
        vm.expectRevert(bytes("claim topics cannot be empty"));
        trustedIssuersRegistry.updateIssuerClaimTopics(claimIssuerContract, new uint256[](0));
    }

    function test_updateIssuerClaimTopics_ReplacesTheTopicsOfTheIssuer() public {
        uint256[] memory previousTopics = trustedIssuersRegistry.getTrustedIssuerClaimTopics(claimIssuerContract);
        uint256[] memory newTopics = _uintArray(66, 100);

        vm.expectEmit(address(trustedIssuersRegistry));
        emit ClaimTopicsUpdated(claimIssuerContract, newTopics);
        vm.prank(deployer);
        trustedIssuersRegistry.updateIssuerClaimTopics(claimIssuerContract, newTopics);

        assertTrue(trustedIssuersRegistry.hasClaimTopic(address(claimIssuerContract), 66), "topic 66 should be trusted");
        assertTrue(
            trustedIssuersRegistry.hasClaimTopic(address(claimIssuerContract), 100), "topic 100 should be trusted"
        );
        assertFalse(
            trustedIssuersRegistry.hasClaimTopic(address(claimIssuerContract), previousTopics[0]),
            "the previous topic should no longer be trusted"
        );
        assertEq(trustedIssuersRegistry.getTrustedIssuerClaimTopics(claimIssuerContract), newTopics, "stored topics");
    }

    /// @dev The issuer is not the first one listed under its topic: the update has to search the list for it.
    function test_updateIssuerClaimTopics_RemovesAnIssuerListedAfterAnother() public {
        IClaimIssuer secondIssuer = IClaimIssuer(anotherWallet);
        vm.startPrank(deployer);
        trustedIssuersRegistry.addTrustedIssuer(secondIssuer, _uintArray(CLAIM_TOPIC));

        trustedIssuersRegistry.updateIssuerClaimTopics(secondIssuer, _uintArray(66));
        vm.stopPrank();

        IClaimIssuer[] memory issuersOfTheTopic = trustedIssuersRegistry.getTrustedIssuersForClaimTopic(CLAIM_TOPIC);
        assertEq(issuersOfTheTopic.length, 1, "one issuer left under the topic");
        assertEq(address(issuersOfTheTopic[0]), address(claimIssuerContract), "the first issuer stays");
        assertTrue(trustedIssuersRegistry.hasClaimTopic(address(secondIssuer), 66), "new topic of the second issuer");
    }

    // ----- getTrustedIssuerClaimTopics -----

    function test_getTrustedIssuerClaimTopics_RevertWhen_IssuerIsNotTrusted() public {
        vm.expectRevert(bytes("trusted Issuer doesn't exist"));
        trustedIssuersRegistry.getTrustedIssuerClaimTopics(IClaimIssuer(deployer));
    }

    // ----- Helpers -----

    /// @dev The topics 0, 1, ..., `_length` - 1.
    function _sequence(uint256 _length) private pure returns (uint256[] memory topics) {
        topics = new uint256[](_length);
        for (uint256 i = 0; i < _length; ++i) {
            topics[i] = i;
        }
    }

}
