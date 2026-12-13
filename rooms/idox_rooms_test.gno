package idox_rooms

import (
	"testing"
)

func TestRenderUnknownRoomJSON(t *testing.T) {
	got := Render("json/room/missing-room")
	want := `{"error":"room not found"}`
	if got != want {
		t.Fatalf("expected %s, got %s", want, got)
	}
}
