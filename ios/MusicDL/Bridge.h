#ifndef MusicDL_Bridge_h
#define MusicDL_Bridge_h
// Ownership: every returned UTF-8 string must be released with MusicDLFree.
char *MusicDLStart(char *root);
char *MusicDLResolve(char *song, int fallback);
void MusicDLBeginResolve(char *id);
void MusicDLCancelResolve(char *id);
char *MusicDLResolveRequest(char *id, char *song, int fallback);
char *MusicDLSearchRequest(char *id, char *request);
char *MusicDLRequest(char *request);
void MusicDLFree(char *value);
#endif
