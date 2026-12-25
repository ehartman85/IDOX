package idox_creds

import (
	"chain/runtime"
	"crypto/merkle"
	"encoding/hex"
	"strconv"
	"strings"
)

var (
	activeMerkleRoot []byte
	eventChainRoot   []byte
	activeLeafCount  int
	commitEventCount uint64
	lastCommitBlock  int64
)

func putUint32BE(dst []byte, v uint32) {
	dst[0] = byte(v >> 24)
	dst[1] = byte(v >> 16)
	dst[2] = byte(v >> 8)
	dst[3] = byte(v)
}

func encodeByteSlices(items [][]byte) []byte {
	totalLen := 4
	for _, it := range items {
		totalLen += 4 + len(it)
	}
	buf := make([]byte, totalLen)
	putUint32BE(buf[0:4], uint32(len(items)))
	off := 4
	for _, it := range items {
		putUint32BE(buf[off:off+4], uint32(len(it)))
		off += 4
		copy(buf[off:off+len(it)], it)
		off += len(it)
	}
	return buf
}

func largestPowerOf2LessThan(n int) int {
	k := 1
	for k*2 < n {
		k *= 2
	}
	return k
}

func simpleRoot(items [][]byte) []byte {
	n := len(items)
	if n == 0 {
		return nil
	}
	if n == 1 {
		return merkle.LeafHash(items[0])
	}
	k := largestPowerOf2LessThan(n)
	return merkle.InnerHash(simpleRoot(items[:k]), simpleRoot(items[k:]))
}

func buildSimpleAunts(items [][]byte, index int) []byte {
	if len(items) <= 1 {
		return nil
	}
	k := largestPowerOf2LessThan(len(items))
	if index < k {
		sub := buildSimpleAunts(items[:k], index)
		return append(sub, simpleRoot(items[k:])...)
	}
	sub := buildSimpleAunts(items[k:], index-k)
	return append(sub, simpleRoot(items[:k])...)
}

func canonicalCredentialLeaf(tag string, c *Credential) []byte {
	rev := "false"
	if c.Revoked {
		rev = "true"
	}
	s := "v1|" + tag + "|" +
		strconv.FormatUint(c.TokenID, 10) + "|" +
		c.Owner.String() + "|" +
		c.Domain + "|" +
		c.Role + "|" +
		c.CredType + "|" +
		c.Jurisdiction + "|" +
		strconv.FormatInt(c.ExpiresBlock, 10) + "|" +
		rev + "|" +
		c.DossierHash
	return []byte(s)
}

func collectActiveLeaves() ([]uint64, [][]byte) {
	var ids []uint64
	var leaves [][]byte
	credentials.Iterate("", "", func(_ string, value any) bool {
		c := value.(*Credential)
		if isActive(c) {
			ids = append(ids, c.TokenID)
			leaves = append(leaves, canonicalCredentialLeaf("ACTIVE", c))
		}
		return false
	})
	return ids, leaves
}

func recomputeActiveRoot() {
	_, leaves := collectActiveLeaves()
	activeLeafCount = len(leaves)
	if len(leaves) == 0 {
		activeMerkleRoot = nil
	} else {
		activeMerkleRoot = merkle.HashFromByteSlices(encodeByteSlices(leaves))
	}
	lastCommitBlock = runtime.ChainHeight()
}

func recordCommitment(eventType string, c *Credential) {
	commitEventCount++
	evLeaf := canonicalCredentialLeaf(eventType, c)
	evHash := merkle.LeafHash(evLeaf)
	if len(eventChainRoot) == 0 {
		eventChainRoot = evHash
	} else {
		eventChainRoot = merkle.InnerHash(eventChainRoot, evHash)
	}
	recomputeActiveRoot()
}

// RefreshCommitmentRoot recomputes the active-set root (e.g. after natural block expiry).
func RefreshCommitmentRoot(_ realm) string {
	recomputeActiveRoot()
	return GetActiveMerkleRoot()
}

func GetActiveMerkleRoot() string {
	if len(activeMerkleRoot) == 0 {
		return ""
	}
	return hex.EncodeToString(activeMerkleRoot)
}

func GetEventCommitmentRoot() string {
	if len(eventChainRoot) == 0 {
		return ""
	}
	return hex.EncodeToString(eventChainRoot)
}

func VerifyCredentialProof(leaf string, index int, total int, auntsHex string) bool {
	if len(activeMerkleRoot) == 0 {
		return false
	}
	aunts, err := hex.DecodeString(auntsHex)
	if err != nil {
		return false
	}
	return merkle.VerifySimpleProof(activeMerkleRoot, []byte(leaf), index, total, aunts)
}

func escapeCommitJSON(s string) string {
	s = strings.ReplaceAll(s, `\`, `\\`)
	s = strings.ReplaceAll(s, `"`, `\"`)
	return s
}

func RenderCommitmentJSON() string {
	return `{"active_root_hex":"` + GetActiveMerkleRoot() +
		`","event_root_hex":"` + GetEventCommitmentRoot() +
		`","active_count":` + strconv.Itoa(activeLeafCount) +
		`,"event_count":` + strconv.FormatUint(commitEventCount, 10) +
		`,"last_commit_block":` + strconv.FormatInt(lastCommitBlock, 10) +
		`,"current_block":` + strconv.FormatInt(runtime.ChainHeight(), 10) + `}`
}

func GetActiveProofJSON(tokenID uint64) string {
	ids, leaves := collectActiveLeaves()
	idx := -1
	for i, id := range ids {
		if id == tokenID {
			idx = i
			break
		}
	}
	if idx < 0 {
		return `{"found":false,"token_id":` + strconv.FormatUint(tokenID, 10) + `,"reason":"not active or not found"}`
	}
	root := merkle.HashFromByteSlices(encodeByteSlices(leaves))
	aunts := buildSimpleAunts(leaves, idx)
	return `{"found":true,"token_id":` + strconv.FormatUint(tokenID, 10) +
		`,"root_hex":"` + hex.EncodeToString(root) +
		`","leaf":"` + escapeCommitJSON(string(leaves[idx])) +
		`","index":` + strconv.Itoa(idx) +
		`,"total":` + strconv.Itoa(len(leaves)) +
		`,"aunts_hex":"` + hex.EncodeToString(aunts) +
		`","block_height":` + strconv.FormatInt(runtime.ChainHeight(), 10) + `}`
}
