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

import { Test } from "@forge-std/Test.sol";
import { IClaimIssuer } from "@onchain-id/solidity/contracts/interface/IClaimIssuer.sol";

import { TrustedIssuersRegistry } from "contracts/registry/implementation/TrustedIssuersRegistry.sol";

/// @title TrustedIssuersRegistryHandler
/// @notice Adds, updates and removes issuers from a fixed pool, with topic lists drawn from a small set so that
///         duplicates and overlaps are frequent, and lists that are empty or too long now and then. Keeps a ghost copy
///         of each issuer's topics.
contract TrustedIssuersRegistryHandler is Test {

    /// @dev A topic list longer than this is refused; one entry more than that is drawn now and then.
    uint256 internal constant MAX_TOPICS_PER_ISSUER = 15;

    TrustedIssuersRegistry public immutable registry;
    address public immutable owner;

    IClaimIssuer[] internal issuers;
    uint256[] internal topics;

    /// @dev Issuer => the topics it should be trusted for, in the order the registry received them.
    mapping(address => uint256[]) internal ghostTopics;

    uint256 public callsAdd;
    uint256 public callsUpdate;
    uint256 public callsRemove;
    uint256 public successfulAdds;
    uint256 public successfulUpdates;
    uint256 public successfulRemoves;

    constructor(
        TrustedIssuersRegistry _registry,
        address _owner,
        IClaimIssuer[] memory _issuers,
        uint256[] memory _topics
    ) {
        registry = _registry;
        owner = _owner;
        issuers = _issuers;
        topics = _topics;
        for (uint256 i = 0; i < _issuers.length; ++i) {
            if (_registry.isTrustedIssuer(address(_issuers[i]))) {
                ghostTopics[address(_issuers[i])] = _registry.getTrustedIssuerClaimTopics(_issuers[i]);
            }
        }
    }

    function addTrustedIssuer(uint256 _issuerSeed, uint256[] calldata _topicSeeds) external {
        ++callsAdd;
        IClaimIssuer issuer = _issuer(_issuerSeed);
        uint256[] memory issuerTopics = _topicList(_topicSeeds);

        vm.prank(owner);
        try registry.addTrustedIssuer(issuer, issuerTopics) {
            ++successfulAdds;
            ghostTopics[address(issuer)] = issuerTopics;
        } catch { }
    }

    function updateIssuerClaimTopics(uint256 _issuerSeed, uint256[] calldata _topicSeeds) external {
        ++callsUpdate;
        IClaimIssuer issuer = _issuer(_issuerSeed);
        uint256[] memory issuerTopics = _topicList(_topicSeeds);

        vm.prank(owner);
        try registry.updateIssuerClaimTopics(issuer, issuerTopics) {
            ++successfulUpdates;
            ghostTopics[address(issuer)] = issuerTopics;
        } catch { }
    }

    function removeTrustedIssuer(uint256 _issuerSeed) external {
        ++callsRemove;
        IClaimIssuer issuer = _issuer(_issuerSeed);

        vm.prank(owner);
        try registry.removeTrustedIssuer(issuer) {
            ++successfulRemoves;
            delete ghostTopics[address(issuer)];
        } catch { }
    }

    // ----- Views used by the invariant contract -----

    function issuerCount() external view returns (uint256) {
        return issuers.length;
    }

    function issuerAt(uint256 _index) external view returns (IClaimIssuer) {
        return issuers[_index];
    }

    function topicCount() external view returns (uint256) {
        return topics.length;
    }

    function topicAt(uint256 _index) external view returns (uint256) {
        return topics[_index];
    }

    function ghostTopicsOf(IClaimIssuer _issuer) external view returns (uint256[] memory) {
        return ghostTopics[address(_issuer)];
    }

    // ----- Internals -----

    function _issuer(uint256 _seed) private view returns (IClaimIssuer) {
        return issuers[_seed % issuers.length];
    }

    /// @dev Between 0 and 16 topics from the set: mostly valid lists, and now and then an empty list or a list of
    ///  16, which the registry must refuse.
    function _topicList(uint256[] calldata _seeds) private view returns (uint256[] memory list) {
        uint256 length = _seeds.length % (MAX_TOPICS_PER_ISSUER + 2);
        list = new uint256[](length);
        for (uint256 i = 0; i < length; ++i) {
            list[i] = topics[_seeds[i] % topics.length];
        }
    }

}
