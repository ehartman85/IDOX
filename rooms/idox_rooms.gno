package idox_rooms

import (
	"chain/runtime"
	"strconv"
	"strings"

	"gno.land/p/nt/avl/v0"
	"gno.land/p/nt/ufmt/v0"
	"gno.land/r/edwin/idox_creds"
)

type RoomMode uint8

const (
	ModePublicBoard  RoomMode = 1
	ModePrivateVault RoomMode = 2
)

type PublicPost struct {
	Sender      address
	BodyOrCID   string
	BlockHeight int64
}

type Room struct {
	ID                   string
	Mode                 RoomMode
	RequiredCredType     string
	RequiredJurisdiction string
	VaultID              string
	WrappedKeys          *avl.Tree
	HeadCID              string
	Posts                []PublicPost
	Archived             bool
	Creator              address
}

var (
	rooms      *avl.Tree
	memberKeys *avl.Tree
	admin      address
)

func init(cur realm) {
	rooms = avl.NewTree()
	memberKeys = avl.NewTree()
	admin = cur.Previous().Address()
}

func RegisterEncryptionKey(cur realm, encPubKey, credType, jurisdiction string) {
	caller := cur.Previous().Address()
	if strings.TrimSpace(encPubKey) == "" {
		panic("encryption public key cannot be empty")
	}
	if !idox_creds.HasActiveCredential(caller, credType, jurisdiction) {
		panic("active soulbound credential required to register messaging key")
	}
	memberKeys.Set(caller.String(), encPubKey)
}

func CreateRoom(cur realm, roomID string, mode uint8, credType, jurisdiction, vaultID string) {
	caller := cur.Previous().Address()
	if strings.TrimSpace(roomID) == "" || rooms.Has(roomID) {
		panic("invalid or duplicate roomID")
	}
	m := RoomMode(mode)
	if m != ModePublicBoard && m != ModePrivateVault {
		panic("invalid room mode: use 1 or 2")
	}
	if credType != "" && !idox_creds.HasActiveCredential(caller, credType, jurisdiction) {
		panic("caller lacks required soulbound credential")
	}
	rooms.Set(roomID, &Room{
		ID:                   roomID,
		Mode:                 m,
		RequiredCredType:     credType,
		RequiredJurisdiction: jurisdiction,
		VaultID:              vaultID,
		WrappedKeys:          avl.NewTree(),
		Creator:              caller,
	})
}

func SetWrappedKey(cur realm, roomID string, member address, wrappedKey string) {
	room := mustAuthorizeWrite(cur, roomID)
	if room.Mode != ModePrivateVault {
		panic("wrapped keys apply only to private vault rooms")
	}
	if room.RequiredCredType != "" && !idox_creds.HasActiveCredential(member, room.RequiredCredType, room.RequiredJurisdiction) {
		panic("target member lacks required soulbound credential")
	}
	room.WrappedKeys.Set(member.String(), wrappedKey)
}

func PostPublic(cur realm, roomID, bodyOrCID string) {
	room := mustAuthorizeWrite(cur, roomID)
	if room.Mode != ModePublicBoard {
		panic("room is private; use SyncEncryptedHead")
	}
	if strings.TrimSpace(bodyOrCID) == "" {
		panic("post body cannot be empty")
	}
	room.Posts = append(room.Posts, PublicPost{
		Sender:      cur.Previous().Address(),
		BodyOrCID:   bodyOrCID,
		BlockHeight: runtime.ChainHeight(),
	})
}

func SyncEncryptedHead(cur realm, roomID, newHeadCID string) {
	room := mustAuthorizeWrite(cur, roomID)
	if room.Mode != ModePrivateVault {
		panic("room is public; use PostPublic")
	}
	if strings.TrimSpace(newHeadCID) == "" {
		panic("head CID cannot be empty")
	}
	room.HeadCID = newHeadCID
}

func ArchiveRoom(cur realm, roomID string) {
	caller := cur.Previous().Address()
	room := mustGetRoom(roomID)
	if caller != room.Creator && caller != admin {
		panic("unauthorized to archive room")
	}
	room.Archived = true
}

func CanAccess(roomID string, user address) bool {
	v := rooms.Get(roomID)
	if v == nil {
		return false
	}
	room := v.(*Room)
	if room.RequiredCredType != "" && !idox_creds.HasActiveCredential(user, room.RequiredCredType, room.RequiredJurisdiction) {
		return false
	}
	return true
}

func mustGetRoom(roomID string) *Room {
	v := rooms.Get(roomID)
	if v == nil {
		panic("room not found")
	}
	return v.(*Room)
}

func mustAuthorizeWrite(cur realm, roomID string) *Room {
	caller := cur.Previous().Address()
	room := mustGetRoom(roomID)
	if room.Archived {
		panic("room is archived")
	}
	if room.RequiredCredType != "" && !idox_creds.HasActiveCredential(caller, room.RequiredCredType, room.RequiredJurisdiction) {
		panic("soulbound credential missing or revoked")
	}
	return room
}

func Render(path string) string {
	if strings.HasPrefix(path, "json/room/") {
		raw := strings.TrimPrefix(path, "json/room/")
		roomID := raw
		cursor := 0
		if idx := strings.Index(raw, "?cursor="); idx != -1 {
			roomID = raw[:idx]
			if c, err := strconv.Atoi(raw[idx+8:]); err == nil && c >= 0 {
				cursor = c
			}
		}
		return renderRoomJSON(roomID, cursor)
	}
	if path == "" {
		var sb strings.Builder
		sb.WriteString("# Idox Soulbound Rooms\n\n")
		rooms.Iterate("", "", func(key string, value any) bool {
			r := value.(*Room)
			modeStr := "PUBLIC_BOARD"
			if r.Mode == ModePrivateVault {
				modeStr = "PRIVATE_VAULT"
			}
			sb.WriteString(ufmt.Sprintf("- **%s** (%s) | Cred: `%s` (%s) | Vault: `%s` | Archived: %v\n",
				r.ID, modeStr, r.RequiredCredType, r.RequiredJurisdiction, r.VaultID, r.Archived))
			return false
		})
		return sb.String()
	}
	return "404: unknown render path"
}

func renderRoomJSON(roomID string, cursor int) string {
	v := rooms.Get(roomID)
	if v == nil {
		return `{"error":"room not found"}`
	}
	r := v.(*Room)
	var postsJSON strings.Builder
	postsJSON.WriteString("[")
	first := true
	for i := cursor; i < len(r.Posts); i++ {
		if !first {
			postsJSON.WriteString(",")
		}
		first = false
		p := r.Posts[i]
		postsJSON.WriteString(ufmt.Sprintf(`{"sender":%q,"body_or_cid":%q,"block_height":%d}`,
			p.Sender.String(), p.BodyOrCID, p.BlockHeight))
	}
	postsJSON.WriteString("]")
	return ufmt.Sprintf(`{"id":%q,"mode":%d,"required_cred":%q,"jurisdiction":%q,"vault_id":%q,"head_cid":%q,"archived":%v,"total_posts":%d,"posts":%s}`,
		r.ID, uint8(r.Mode), r.RequiredCredType, r.RequiredJurisdiction, r.VaultID, r.HeadCID, r.Archived, len(r.Posts), postsJSON.String())
}
