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

import { StdInvariant } from "@forge-std/StdInvariant.sol";
import { console } from "@forge-std/console.sol";
import { IClaimIssuer } from "@onchain-id/solidity/contracts/interface/IClaimIssuer.sol";

import { TREXSuiteTest } from "test/integration/helpers/TREXSuiteTest.sol";
import { TrustedIssuersRegistryHandler } from "test/invariant/handlers/TrustedIssuersRegistryHandler.sol";

/// @title TrustedIssuersRegistry invariants
/// @notice Stateful fuzzing of the suite's TrustedIssuersRegistry: the suite's ClaimIssuer and five more issuers, over
///         six small topics and the suite's own topic. The registry keeps the relation twice, issuer -> topics and
///         topic -> issuers; these invariants check that both views stay the same relation.
///
/// Invariants:
///   INV-1  getTrustedIssuerClaimTopics(issuer) is the list the issuer was last given, and nothing once removed
///   INV-2  for every issuer and topic, the issuer appears under the topic as many times as the topic appears in the
///          issuer's list (duplicates included), and hasClaimTopic agrees
///   INV-3  getTrustedIssuers lists every trusted issuer once and nothing else, at most 50 of them
///   INV-4  a trusted issuer has between 1 and 15 topics
contract TrustedIssuersRegistryInvariants is StdInvariant, TREXSuiteTest {

    uint256 internal constant SMALL_TOPICS = 6;

    TrustedIssuersRegistryHandler internal handler;

    function setUp() public override {
        super.setUp();

        IClaimIssuer[] memory issuers = new IClaimIssuer[](6);
        issuers[0] = claimIssuerContract;
        for (uint256 i = 1; i < issuers.length; ++i) {
            issuers[i] = IClaimIssuer(makeAddr(string.concat("issuer", vm.toString(i))));
        }
        uint256[] memory topics = new uint256[](SMALL_TOPICS + 1);
        for (uint256 topic = 0; topic < SMALL_TOPICS; ++topic) {
            topics[topic] = topic;
        }
        topics[SMALL_TOPICS] = CLAIM_TOPIC;
        handler = new TrustedIssuersRegistryHandler(trustedIssuersRegistry, deployer, issuers, topics);

        targetContract(address(handler));
        bytes4[] memory selectors = new bytes4[](3);
        selectors[0] = TrustedIssuersRegistryHandler.addTrustedIssuer.selector;
        selectors[1] = TrustedIssuersRegistryHandler.updateIssuerClaimTopics.selector;
        selectors[2] = TrustedIssuersRegistryHandler.removeTrustedIssuer.selector;
        targetSelector(FuzzSelector({ addr: address(handler), selectors: selectors }));
    }

    /// INV-1
    function invariant_issuerTopicsAreTheLastListGiven() public view {
        for (uint256 i = 0; i < handler.issuerCount(); ++i) {
            IClaimIssuer issuer = handler.issuerAt(i);
            uint256[] memory expected = handler.ghostTopicsOf(issuer);
            assertEq(trustedIssuersRegistry.isTrustedIssuer(address(issuer)), expected.length > 0, "INV-1 trusted");
            if (expected.length > 0) {
                assertEq(trustedIssuersRegistry.getTrustedIssuerClaimTopics(issuer), expected, "INV-1 topics");
            }
        }
    }

    /// INV-2
    function invariant_bothViewsDescribeTheSameRelation() public view {
        for (uint256 t = 0; t < handler.topicCount(); ++t) {
            uint256 topic = handler.topicAt(t);
            IClaimIssuer[] memory listed = trustedIssuersRegistry.getTrustedIssuersForClaimTopic(topic);
            uint256 expectedTotal;
            for (uint256 i = 0; i < handler.issuerCount(); ++i) {
                IClaimIssuer issuer = handler.issuerAt(i);
                uint256 expected = _count(handler.ghostTopicsOf(issuer), topic);
                expectedTotal += expected;
                assertEq(_count(listed, issuer), expected, "INV-2 topic -> issuers disagrees with issuer -> topics");
                assertEq(
                    trustedIssuersRegistry.hasClaimTopic(address(issuer), topic), expected > 0, "INV-2 hasClaimTopic"
                );
            }
            assertEq(listed.length, expectedTotal, "INV-2 an unknown issuer is listed under a topic");
        }
    }

    /// INV-3
    function invariant_trustedIssuersAreListedOnce() public view {
        IClaimIssuer[] memory listed = trustedIssuersRegistry.getTrustedIssuers();
        uint256 trusted;
        for (uint256 i = 0; i < handler.issuerCount(); ++i) {
            IClaimIssuer issuer = handler.issuerAt(i);
            bool isTrusted = handler.ghostTopicsOf(issuer).length > 0;
            if (isTrusted) ++trusted;
            assertEq(_count(listed, issuer), isTrusted ? 1 : 0, "INV-3 an issuer is listed other than once");
        }
        assertEq(listed.length, trusted, "INV-3 an unknown issuer is listed");
        assertLe(listed.length, 50, "INV-3 more than 50 issuers");
    }

    /// INV-4
    function invariant_trustedIssuersHaveOneToFifteenTopics() public view {
        IClaimIssuer[] memory listed = trustedIssuersRegistry.getTrustedIssuers();
        for (uint256 i = 0; i < listed.length; ++i) {
            uint256 topicCount = trustedIssuersRegistry.getTrustedIssuerClaimTopics(listed[i]).length;
            assertGt(topicCount, 0, "INV-4 a trusted issuer without topic");
            assertLe(topicCount, 15, "INV-4 a trusted issuer with more than 15 topics");
        }
    }

    function invariant_callSummary() public view {
        console.log("add    ", handler.callsAdd(), "succeeded", handler.successfulAdds());
        console.log("update ", handler.callsUpdate(), "succeeded", handler.successfulUpdates());
        console.log("remove ", handler.callsRemove(), "succeeded", handler.successfulRemoves());
    }

    function _count(uint256[] memory _values, uint256 _value) private pure returns (uint256 occurrences) {
        for (uint256 i = 0; i < _values.length; ++i) {
            if (_values[i] == _value) ++occurrences;
        }
    }

    function _count(IClaimIssuer[] memory _values, IClaimIssuer _value) private pure returns (uint256 occurrences) {
        for (uint256 i = 0; i < _values.length; ++i) {
            if (_values[i] == _value) ++occurrences;
        }
    }

}
