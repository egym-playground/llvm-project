; ModuleID = 'fib_manual'
source_filename = "fib_manual"
target datalayout = "e-m:e-p:16:8-i8:8-i16:8-i32:8-i64:8-f32:8-f64:8-n8:16-a:8"
target triple = "mcs51-unknown-none-elf"

define i8 @fib(i8 %n) {
entry:
  %cmp0 = icmp eq i8 %n, 0
  br i1 %cmp0, label %ret0, label %check1

ret0:
  ret i8 0

check1:
  %cmp1 = icmp eq i8 %n, 1
  br i1 %cmp1, label %ret1, label %check2

ret1:
  ret i8 1

check2:
  %cmp2 = icmp eq i8 %n, 2
  br i1 %cmp2, label %ret2, label %check3

ret2:
  ret i8 1

check3:
  %cmp3 = icmp eq i8 %n, 3
  br i1 %cmp3, label %ret3, label %check4

ret3:
  ret i8 2

check4:
  %cmp4 = icmp eq i8 %n, 4
  br i1 %cmp4, label %ret4, label %check5

ret4:
  ret i8 3

check5:
  %cmp5 = icmp eq i8 %n, 5
  br i1 %cmp5, label %ret5, label %check6

ret5:
  ret i8 5

check6:
  %cmp6 = icmp eq i8 %n, 6
  br i1 %cmp6, label %ret6, label %check7

ret6:
  ret i8 8

check7:
  %cmp7 = icmp eq i8 %n, 7
  br i1 %cmp7, label %ret7, label %check8

ret7:
  ret i8 13

check8:
  %cmp8 = icmp eq i8 %n, 8
  br i1 %cmp8, label %ret8, label %check9

ret8:
  ret i8 21

check9:
  %cmp9 = icmp eq i8 %n, 9
  br i1 %cmp9, label %ret9, label %check10

ret9:
  ret i8 34

check10:
  %cmp10 = icmp eq i8 %n, 10
  br i1 %cmp10, label %ret10, label %check11

ret10:
  ret i8 55

check11:
  %cmp11 = icmp eq i8 %n, 11
  br i1 %cmp11, label %ret11, label %check12

ret11:
  ret i8 89

check12:
  %cmp12 = icmp eq i8 %n, 12
  br i1 %cmp12, label %ret12, label %check13

ret12:
  ret i8 144

check13:
  %cmp13 = icmp eq i8 %n, 13
  br i1 %cmp13, label %ret13, label %check14

ret13:
  ret i8 233

check14:
  %cmp14 = icmp eq i8 %n, 14
  br i1 %cmp14, label %ret14, label %check15

ret14:
  ret i8 121

check15:
  %cmp15 = icmp eq i8 %n, 15
  br i1 %cmp15, label %ret15, label %check16

ret15:
  ret i8 98

check16:
  %cmp16 = icmp eq i8 %n, 16
  br i1 %cmp16, label %ret16, label %check17

ret16:
  ret i8 219

check17:
  %cmp17 = icmp eq i8 %n, 17
  br i1 %cmp17, label %ret17, label %check18

ret17:
  ret i8 61

check18:
  %cmp18 = icmp eq i8 %n, 18
  br i1 %cmp18, label %ret18, label %check19

ret18:
  ret i8 24

check19:
  %cmp19 = icmp eq i8 %n, 19
  br i1 %cmp19, label %ret19, label %check20

ret19:
  ret i8 85

check20:
  %cmp20 = icmp eq i8 %n, 20
  br i1 %cmp20, label %ret20, label %check21

ret20:
  ret i8 109

check21:
  %cmp21 = icmp eq i8 %n, 21
  br i1 %cmp21, label %ret21, label %check22

ret21:
  ret i8 194

check22:
  %cmp22 = icmp eq i8 %n, 22
  br i1 %cmp22, label %ret22, label %check23

ret22:
  ret i8 47

check23:
  %cmp23 = icmp eq i8 %n, 23
  br i1 %cmp23, label %ret23, label %check24

ret23:
  ret i8 241

check24:
  %cmp24 = icmp eq i8 %n, 24
  br i1 %cmp24, label %ret24, label %check25

ret24:
  ret i8 32

check25:
  %cmp25 = icmp eq i8 %n, 25
  br i1 %cmp25, label %ret25, label %check26

ret25:
  ret i8 17

check26:
  %cmp26 = icmp eq i8 %n, 26
  br i1 %cmp26, label %ret26, label %check27

ret26:
  ret i8 49

check27:
  %cmp27 = icmp eq i8 %n, 27
  br i1 %cmp27, label %ret27, label %check28

ret27:
  ret i8 66

check28:
  %cmp28 = icmp eq i8 %n, 28
  br i1 %cmp28, label %ret28, label %check29

ret28:
  ret i8 115

check29:
  %cmp29 = icmp eq i8 %n, 29
  br i1 %cmp29, label %ret29, label %check30

ret29:
  ret i8 181

check30:
  %cmp30 = icmp eq i8 %n, 30
  br i1 %cmp30, label %ret30, label %check31

ret30:
  ret i8 40

check31:
  %cmp31 = icmp eq i8 %n, 31
  br i1 %cmp31, label %ret31, label %check32

ret31:
  ret i8 221

check32:
  %cmp32 = icmp eq i8 %n, 32
  br i1 %cmp32, label %ret32, label %check33

ret32:
  ret i8 5

check33:
  %cmp33 = icmp eq i8 %n, 33
  br i1 %cmp33, label %ret33, label %check34

ret33:
  ret i8 226

check34:
  %cmp34 = icmp eq i8 %n, 34
  br i1 %cmp34, label %ret34, label %check35

ret34:
  ret i8 231

check35:
  %cmp35 = icmp eq i8 %n, 35
  br i1 %cmp35, label %ret35, label %check36

ret35:
  ret i8 201

check36:
  %cmp36 = icmp eq i8 %n, 36
  br i1 %cmp36, label %ret36, label %check37

ret36:
  ret i8 176

check37:
  %cmp37 = icmp eq i8 %n, 37
  br i1 %cmp37, label %ret37, label %check38

ret37:
  ret i8 121

check38:
  %cmp38 = icmp eq i8 %n, 38
  br i1 %cmp38, label %ret38, label %check39

ret38:
  ret i8 41

check39:
  %cmp39 = icmp eq i8 %n, 39
  br i1 %cmp39, label %ret39, label %check40

ret39:
  ret i8 162

check40:
  %cmp40 = icmp eq i8 %n, 40
  br i1 %cmp40, label %ret40, label %check41

ret40:
  ret i8 203

check41:
  %cmp41 = icmp eq i8 %n, 41
  br i1 %cmp41, label %ret41, label %check42

ret41:
  ret i8 109

check42:
  %cmp42 = icmp eq i8 %n, 42
  br i1 %cmp42, label %ret42, label %check43

ret42:
  ret i8 56

check43:
  %cmp43 = icmp eq i8 %n, 43
  br i1 %cmp43, label %ret43, label %check44

ret43:
  ret i8 165

check44:
  %cmp44 = icmp eq i8 %n, 44
  br i1 %cmp44, label %ret44, label %check45

ret44:
  ret i8 221

check45:
  %cmp45 = icmp eq i8 %n, 45
  br i1 %cmp45, label %ret45, label %check46

ret45:
  ret i8 130

check46:
  %cmp46 = icmp eq i8 %n, 46
  br i1 %cmp46, label %ret46, label %check47

ret46:
  ret i8 95

check47:
  %cmp47 = icmp eq i8 %n, 47
  br i1 %cmp47, label %ret47, label %check48

ret47:
  ret i8 225

check48:
  %cmp48 = icmp eq i8 %n, 48
  br i1 %cmp48, label %ret48, label %check49

ret48:
  ret i8 64

check49:
  %cmp49 = icmp eq i8 %n, 49
  br i1 %cmp49, label %ret49, label %check50

ret49:
  ret i8 33

check50:
  %cmp50 = icmp eq i8 %n, 50
  br i1 %cmp50, label %ret50, label %check51

ret50:
  ret i8 97

check51:
  %cmp51 = icmp eq i8 %n, 51
  br i1 %cmp51, label %ret51, label %check52

ret51:
  ret i8 130

check52:
  %cmp52 = icmp eq i8 %n, 52
  br i1 %cmp52, label %ret52, label %check53

ret52:
  ret i8 227

check53:
  %cmp53 = icmp eq i8 %n, 53
  br i1 %cmp53, label %ret53, label %check54

ret53:
  ret i8 101

check54:
  %cmp54 = icmp eq i8 %n, 54
  br i1 %cmp54, label %ret54, label %check55

ret54:
  ret i8 72

check55:
  %cmp55 = icmp eq i8 %n, 55
  br i1 %cmp55, label %ret55, label %check56

ret55:
  ret i8 173

check56:
  %cmp56 = icmp eq i8 %n, 56
  br i1 %cmp56, label %ret56, label %check57

ret56:
  ret i8 245

check57:
  %cmp57 = icmp eq i8 %n, 57
  br i1 %cmp57, label %ret57, label %check58

ret57:
  ret i8 162

check58:
  %cmp58 = icmp eq i8 %n, 58
  br i1 %cmp58, label %ret58, label %check59

ret58:
  ret i8 151

check59:
  %cmp59 = icmp eq i8 %n, 59
  br i1 %cmp59, label %ret59, label %check60

ret59:
  ret i8 57

check60:
  %cmp60 = icmp eq i8 %n, 60
  br i1 %cmp60, label %ret60, label %check61

ret60:
  ret i8 208

check61:
  %cmp61 = icmp eq i8 %n, 61
  br i1 %cmp61, label %ret61, label %check62

ret61:
  ret i8 9

check62:
  %cmp62 = icmp eq i8 %n, 62
  br i1 %cmp62, label %ret62, label %check63

ret62:
  ret i8 217

check63:
  %cmp63 = icmp eq i8 %n, 63
  br i1 %cmp63, label %ret63, label %check64

ret63:
  ret i8 226

check64:
  %cmp64 = icmp eq i8 %n, 64
  br i1 %cmp64, label %ret64, label %check65

ret64:
  ret i8 187

check65:
  %cmp65 = icmp eq i8 %n, 65
  br i1 %cmp65, label %ret65, label %check66

ret65:
  ret i8 157

check66:
  %cmp66 = icmp eq i8 %n, 66
  br i1 %cmp66, label %ret66, label %check67

ret66:
  ret i8 88

check67:
  %cmp67 = icmp eq i8 %n, 67
  br i1 %cmp67, label %ret67, label %check68

ret67:
  ret i8 245

check68:
  %cmp68 = icmp eq i8 %n, 68
  br i1 %cmp68, label %ret68, label %check69

ret68:
  ret i8 77

check69:
  %cmp69 = icmp eq i8 %n, 69
  br i1 %cmp69, label %ret69, label %check70

ret69:
  ret i8 66

check70:
  %cmp70 = icmp eq i8 %n, 70
  br i1 %cmp70, label %ret70, label %check71

ret70:
  ret i8 143

check71:
  %cmp71 = icmp eq i8 %n, 71
  br i1 %cmp71, label %ret71, label %check72

ret71:
  ret i8 209

check72:
  %cmp72 = icmp eq i8 %n, 72
  br i1 %cmp72, label %ret72, label %check73

ret72:
  ret i8 96

check73:
  %cmp73 = icmp eq i8 %n, 73
  br i1 %cmp73, label %ret73, label %check74

ret73:
  ret i8 49

check74:
  %cmp74 = icmp eq i8 %n, 74
  br i1 %cmp74, label %ret74, label %check75

ret74:
  ret i8 145

check75:
  %cmp75 = icmp eq i8 %n, 75
  br i1 %cmp75, label %ret75, label %check76

ret75:
  ret i8 194

check76:
  %cmp76 = icmp eq i8 %n, 76
  br i1 %cmp76, label %ret76, label %check77

ret76:
  ret i8 83

check77:
  %cmp77 = icmp eq i8 %n, 77
  br i1 %cmp77, label %ret77, label %check78

ret77:
  ret i8 21

check78:
  %cmp78 = icmp eq i8 %n, 78
  br i1 %cmp78, label %ret78, label %check79

ret78:
  ret i8 104

check79:
  %cmp79 = icmp eq i8 %n, 79
  br i1 %cmp79, label %ret79, label %check80

ret79:
  ret i8 125

check80:
  %cmp80 = icmp eq i8 %n, 80
  br i1 %cmp80, label %ret80, label %check81

ret80:
  ret i8 229

check81:
  %cmp81 = icmp eq i8 %n, 81
  br i1 %cmp81, label %ret81, label %check82

ret81:
  ret i8 98

check82:
  %cmp82 = icmp eq i8 %n, 82
  br i1 %cmp82, label %ret82, label %check83

ret82:
  ret i8 71

check83:
  %cmp83 = icmp eq i8 %n, 83
  br i1 %cmp83, label %ret83, label %check84

ret83:
  ret i8 169

check84:
  %cmp84 = icmp eq i8 %n, 84
  br i1 %cmp84, label %ret84, label %check85

ret84:
  ret i8 240

check85:
  %cmp85 = icmp eq i8 %n, 85
  br i1 %cmp85, label %ret85, label %check86

ret85:
  ret i8 153

check86:
  %cmp86 = icmp eq i8 %n, 86
  br i1 %cmp86, label %ret86, label %check87

ret86:
  ret i8 137

check87:
  %cmp87 = icmp eq i8 %n, 87
  br i1 %cmp87, label %ret87, label %check88

ret87:
  ret i8 34

check88:
  %cmp88 = icmp eq i8 %n, 88
  br i1 %cmp88, label %ret88, label %check89

ret88:
  ret i8 171

check89:
  %cmp89 = icmp eq i8 %n, 89
  br i1 %cmp89, label %ret89, label %check90

ret89:
  ret i8 205

check90:
  %cmp90 = icmp eq i8 %n, 90
  br i1 %cmp90, label %ret90, label %check91

ret90:
  ret i8 120

check91:
  %cmp91 = icmp eq i8 %n, 91
  br i1 %cmp91, label %ret91, label %check92

ret91:
  ret i8 69

check92:
  %cmp92 = icmp eq i8 %n, 92
  br i1 %cmp92, label %ret92, label %check93

ret92:
  ret i8 189

check93:
  %cmp93 = icmp eq i8 %n, 93
  br i1 %cmp93, label %ret93, label %check94

ret93:
  ret i8 2

check94:
  %cmp94 = icmp eq i8 %n, 94
  br i1 %cmp94, label %ret94, label %check95

ret94:
  ret i8 191

check95:
  %cmp95 = icmp eq i8 %n, 95
  br i1 %cmp95, label %ret95, label %check96

ret95:
  ret i8 193

check96:
  %cmp96 = icmp eq i8 %n, 96
  br i1 %cmp96, label %ret96, label %check97

ret96:
  ret i8 128

check97:
  %cmp97 = icmp eq i8 %n, 97
  br i1 %cmp97, label %ret97, label %check98

ret97:
  ret i8 65

check98:
  %cmp98 = icmp eq i8 %n, 98
  br i1 %cmp98, label %ret98, label %check99

ret98:
  ret i8 193

check99:
  %cmp99 = icmp eq i8 %n, 99
  br i1 %cmp99, label %ret99, label %check100

ret99:
  ret i8 2

check100:
  %cmp100 = icmp eq i8 %n, 100
  br i1 %cmp100, label %ret100, label %check101

ret100:
  ret i8 195

check101:
  %cmp101 = icmp eq i8 %n, 101
  br i1 %cmp101, label %ret101, label %check102

ret101:
  ret i8 197

check102:
  %cmp102 = icmp eq i8 %n, 102
  br i1 %cmp102, label %ret102, label %check103

ret102:
  ret i8 136

check103:
  %cmp103 = icmp eq i8 %n, 103
  br i1 %cmp103, label %ret103, label %check104

ret103:
  ret i8 77

check104:
  %cmp104 = icmp eq i8 %n, 104
  br i1 %cmp104, label %ret104, label %check105

ret104:
  ret i8 213

check105:
  %cmp105 = icmp eq i8 %n, 105
  br i1 %cmp105, label %ret105, label %check106

ret105:
  ret i8 34

check106:
  %cmp106 = icmp eq i8 %n, 106
  br i1 %cmp106, label %ret106, label %check107

ret106:
  ret i8 247

check107:
  %cmp107 = icmp eq i8 %n, 107
  br i1 %cmp107, label %ret107, label %check108

ret107:
  ret i8 25

check108:
  %cmp108 = icmp eq i8 %n, 108
  br i1 %cmp108, label %ret108, label %check109

ret108:
  ret i8 16

check109:
  %cmp109 = icmp eq i8 %n, 109
  br i1 %cmp109, label %ret109, label %check110

ret109:
  ret i8 41

check110:
  %cmp110 = icmp eq i8 %n, 110
  br i1 %cmp110, label %ret110, label %check111

ret110:
  ret i8 57

check111:
  %cmp111 = icmp eq i8 %n, 111
  br i1 %cmp111, label %ret111, label %check112

ret111:
  ret i8 98

check112:
  %cmp112 = icmp eq i8 %n, 112
  br i1 %cmp112, label %ret112, label %check113

ret112:
  ret i8 155

check113:
  %cmp113 = icmp eq i8 %n, 113
  br i1 %cmp113, label %ret113, label %check114

ret113:
  ret i8 253

check114:
  %cmp114 = icmp eq i8 %n, 114
  br i1 %cmp114, label %ret114, label %check115

ret114:
  ret i8 152

check115:
  %cmp115 = icmp eq i8 %n, 115
  br i1 %cmp115, label %ret115, label %check116

ret115:
  ret i8 149

check116:
  %cmp116 = icmp eq i8 %n, 116
  br i1 %cmp116, label %ret116, label %check117

ret116:
  ret i8 45

check117:
  %cmp117 = icmp eq i8 %n, 117
  br i1 %cmp117, label %ret117, label %check118

ret117:
  ret i8 194

check118:
  %cmp118 = icmp eq i8 %n, 118
  br i1 %cmp118, label %ret118, label %check119

ret118:
  ret i8 239

check119:
  %cmp119 = icmp eq i8 %n, 119
  br i1 %cmp119, label %ret119, label %check120

ret119:
  ret i8 177

check120:
  %cmp120 = icmp eq i8 %n, 120
  br i1 %cmp120, label %ret120, label %check121

ret120:
  ret i8 160

check121:
  %cmp121 = icmp eq i8 %n, 121
  br i1 %cmp121, label %ret121, label %check122

ret121:
  ret i8 81

check122:
  %cmp122 = icmp eq i8 %n, 122
  br i1 %cmp122, label %ret122, label %check123

ret122:
  ret i8 241

check123:
  %cmp123 = icmp eq i8 %n, 123
  br i1 %cmp123, label %ret123, label %check124

ret123:
  ret i8 66

check124:
  %cmp124 = icmp eq i8 %n, 124
  br i1 %cmp124, label %ret124, label %check125

ret124:
  ret i8 51

check125:
  %cmp125 = icmp eq i8 %n, 125
  br i1 %cmp125, label %ret125, label %check126

ret125:
  ret i8 117

check126:
  %cmp126 = icmp eq i8 %n, 126
  br i1 %cmp126, label %ret126, label %check127

ret126:
  ret i8 168

check127:
  %cmp127 = icmp eq i8 %n, 127
  br i1 %cmp127, label %ret127, label %check128

ret127:
  ret i8 29

check128:
  %cmp128 = icmp eq i8 %n, 128
  br i1 %cmp128, label %ret128, label %check129

ret128:
  ret i8 197

check129:
  %cmp129 = icmp eq i8 %n, 129
  br i1 %cmp129, label %ret129, label %check130

ret129:
  ret i8 226

check130:
  %cmp130 = icmp eq i8 %n, 130
  br i1 %cmp130, label %ret130, label %check131

ret130:
  ret i8 167

check131:
  %cmp131 = icmp eq i8 %n, 131
  br i1 %cmp131, label %ret131, label %check132

ret131:
  ret i8 137

check132:
  %cmp132 = icmp eq i8 %n, 132
  br i1 %cmp132, label %ret132, label %check133

ret132:
  ret i8 48

check133:
  %cmp133 = icmp eq i8 %n, 133
  br i1 %cmp133, label %ret133, label %check134

ret133:
  ret i8 185

check134:
  %cmp134 = icmp eq i8 %n, 134
  br i1 %cmp134, label %ret134, label %check135

ret134:
  ret i8 233

check135:
  %cmp135 = icmp eq i8 %n, 135
  br i1 %cmp135, label %ret135, label %check136

ret135:
  ret i8 162

check136:
  %cmp136 = icmp eq i8 %n, 136
  br i1 %cmp136, label %ret136, label %check137

ret136:
  ret i8 139

check137:
  %cmp137 = icmp eq i8 %n, 137
  br i1 %cmp137, label %ret137, label %check138

ret137:
  ret i8 45

check138:
  %cmp138 = icmp eq i8 %n, 138
  br i1 %cmp138, label %ret138, label %check139

ret138:
  ret i8 184

check139:
  %cmp139 = icmp eq i8 %n, 139
  br i1 %cmp139, label %ret139, label %check140

ret139:
  ret i8 229

check140:
  %cmp140 = icmp eq i8 %n, 140
  br i1 %cmp140, label %ret140, label %check141

ret140:
  ret i8 157

check141:
  %cmp141 = icmp eq i8 %n, 141
  br i1 %cmp141, label %ret141, label %check142

ret141:
  ret i8 130

check142:
  %cmp142 = icmp eq i8 %n, 142
  br i1 %cmp142, label %ret142, label %check143

ret142:
  ret i8 31

check143:
  %cmp143 = icmp eq i8 %n, 143
  br i1 %cmp143, label %ret143, label %check144

ret143:
  ret i8 161

check144:
  %cmp144 = icmp eq i8 %n, 144
  br i1 %cmp144, label %ret144, label %check145

ret144:
  ret i8 192

check145:
  %cmp145 = icmp eq i8 %n, 145
  br i1 %cmp145, label %ret145, label %check146

ret145:
  ret i8 97

check146:
  %cmp146 = icmp eq i8 %n, 146
  br i1 %cmp146, label %ret146, label %check147

ret146:
  ret i8 33

check147:
  %cmp147 = icmp eq i8 %n, 147
  br i1 %cmp147, label %ret147, label %check148

ret147:
  ret i8 130

check148:
  %cmp148 = icmp eq i8 %n, 148
  br i1 %cmp148, label %ret148, label %check149

ret148:
  ret i8 163

check149:
  %cmp149 = icmp eq i8 %n, 149
  br i1 %cmp149, label %ret149, label %check150

ret149:
  ret i8 37

check150:
  %cmp150 = icmp eq i8 %n, 150
  br i1 %cmp150, label %ret150, label %check151

ret150:
  ret i8 200

check151:
  %cmp151 = icmp eq i8 %n, 151
  br i1 %cmp151, label %ret151, label %check152

ret151:
  ret i8 237

check152:
  %cmp152 = icmp eq i8 %n, 152
  br i1 %cmp152, label %ret152, label %check153

ret152:
  ret i8 181

check153:
  %cmp153 = icmp eq i8 %n, 153
  br i1 %cmp153, label %ret153, label %check154

ret153:
  ret i8 162

check154:
  %cmp154 = icmp eq i8 %n, 154
  br i1 %cmp154, label %ret154, label %check155

ret154:
  ret i8 87

check155:
  %cmp155 = icmp eq i8 %n, 155
  br i1 %cmp155, label %ret155, label %check156

ret155:
  ret i8 249

check156:
  %cmp156 = icmp eq i8 %n, 156
  br i1 %cmp156, label %ret156, label %check157

ret156:
  ret i8 80

check157:
  %cmp157 = icmp eq i8 %n, 157
  br i1 %cmp157, label %ret157, label %check158

ret157:
  ret i8 73

check158:
  %cmp158 = icmp eq i8 %n, 158
  br i1 %cmp158, label %ret158, label %check159

ret158:
  ret i8 153

check159:
  %cmp159 = icmp eq i8 %n, 159
  br i1 %cmp159, label %ret159, label %check160

ret159:
  ret i8 226

check160:
  %cmp160 = icmp eq i8 %n, 160
  br i1 %cmp160, label %ret160, label %check161

ret160:
  ret i8 123

check161:
  %cmp161 = icmp eq i8 %n, 161
  br i1 %cmp161, label %ret161, label %check162

ret161:
  ret i8 93

check162:
  %cmp162 = icmp eq i8 %n, 162
  br i1 %cmp162, label %ret162, label %check163

ret162:
  ret i8 216

check163:
  %cmp163 = icmp eq i8 %n, 163
  br i1 %cmp163, label %ret163, label %check164

ret163:
  ret i8 53

check164:
  %cmp164 = icmp eq i8 %n, 164
  br i1 %cmp164, label %ret164, label %check165

ret164:
  ret i8 13

check165:
  %cmp165 = icmp eq i8 %n, 165
  br i1 %cmp165, label %ret165, label %check166

ret165:
  ret i8 66

check166:
  %cmp166 = icmp eq i8 %n, 166
  br i1 %cmp166, label %ret166, label %check167

ret166:
  ret i8 79

check167:
  %cmp167 = icmp eq i8 %n, 167
  br i1 %cmp167, label %ret167, label %check168

ret167:
  ret i8 145

check168:
  %cmp168 = icmp eq i8 %n, 168
  br i1 %cmp168, label %ret168, label %check169

ret168:
  ret i8 224

check169:
  %cmp169 = icmp eq i8 %n, 169
  br i1 %cmp169, label %ret169, label %check170

ret169:
  ret i8 113

check170:
  %cmp170 = icmp eq i8 %n, 170
  br i1 %cmp170, label %ret170, label %check171

ret170:
  ret i8 81

check171:
  %cmp171 = icmp eq i8 %n, 171
  br i1 %cmp171, label %ret171, label %check172

ret171:
  ret i8 194

check172:
  %cmp172 = icmp eq i8 %n, 172
  br i1 %cmp172, label %ret172, label %check173

ret172:
  ret i8 19

check173:
  %cmp173 = icmp eq i8 %n, 173
  br i1 %cmp173, label %ret173, label %check174

ret173:
  ret i8 213

check174:
  %cmp174 = icmp eq i8 %n, 174
  br i1 %cmp174, label %ret174, label %check175

ret174:
  ret i8 232

check175:
  %cmp175 = icmp eq i8 %n, 175
  br i1 %cmp175, label %ret175, label %check176

ret175:
  ret i8 189

check176:
  %cmp176 = icmp eq i8 %n, 176
  br i1 %cmp176, label %ret176, label %check177

ret176:
  ret i8 165

check177:
  %cmp177 = icmp eq i8 %n, 177
  br i1 %cmp177, label %ret177, label %check178

ret177:
  ret i8 98

check178:
  %cmp178 = icmp eq i8 %n, 178
  br i1 %cmp178, label %ret178, label %check179

ret178:
  ret i8 7

check179:
  %cmp179 = icmp eq i8 %n, 179
  br i1 %cmp179, label %ret179, label %check180

ret179:
  ret i8 105

check180:
  %cmp180 = icmp eq i8 %n, 180
  br i1 %cmp180, label %ret180, label %check181

ret180:
  ret i8 112

check181:
  %cmp181 = icmp eq i8 %n, 181
  br i1 %cmp181, label %ret181, label %check182

ret181:
  ret i8 217

check182:
  %cmp182 = icmp eq i8 %n, 182
  br i1 %cmp182, label %ret182, label %check183

ret182:
  ret i8 73

check183:
  %cmp183 = icmp eq i8 %n, 183
  br i1 %cmp183, label %ret183, label %check184

ret183:
  ret i8 34

check184:
  %cmp184 = icmp eq i8 %n, 184
  br i1 %cmp184, label %ret184, label %check185

ret184:
  ret i8 107

check185:
  %cmp185 = icmp eq i8 %n, 185
  br i1 %cmp185, label %ret185, label %check186

ret185:
  ret i8 141

check186:
  %cmp186 = icmp eq i8 %n, 186
  br i1 %cmp186, label %ret186, label %check187

ret186:
  ret i8 248

check187:
  %cmp187 = icmp eq i8 %n, 187
  br i1 %cmp187, label %ret187, label %check188

ret187:
  ret i8 133

check188:
  %cmp188 = icmp eq i8 %n, 188
  br i1 %cmp188, label %ret188, label %check189

ret188:
  ret i8 125

check189:
  %cmp189 = icmp eq i8 %n, 189
  br i1 %cmp189, label %ret189, label %check190

ret189:
  ret i8 2

check190:
  %cmp190 = icmp eq i8 %n, 190
  br i1 %cmp190, label %ret190, label %check191

ret190:
  ret i8 127

check191:
  %cmp191 = icmp eq i8 %n, 191
  br i1 %cmp191, label %ret191, label %check192

ret191:
  ret i8 129

check192:
  %cmp192 = icmp eq i8 %n, 192
  br i1 %cmp192, label %ret192, label %check193

ret192:
  ret i8 0

check193:
  %cmp193 = icmp eq i8 %n, 193
  br i1 %cmp193, label %ret193, label %check194

ret193:
  ret i8 129

check194:
  %cmp194 = icmp eq i8 %n, 194
  br i1 %cmp194, label %ret194, label %check195

ret194:
  ret i8 129

check195:
  %cmp195 = icmp eq i8 %n, 195
  br i1 %cmp195, label %ret195, label %check196

ret195:
  ret i8 2

check196:
  %cmp196 = icmp eq i8 %n, 196
  br i1 %cmp196, label %ret196, label %check197

ret196:
  ret i8 131

check197:
  %cmp197 = icmp eq i8 %n, 197
  br i1 %cmp197, label %ret197, label %check198

ret197:
  ret i8 133

check198:
  %cmp198 = icmp eq i8 %n, 198
  br i1 %cmp198, label %ret198, label %check199

ret198:
  ret i8 8

check199:
  %cmp199 = icmp eq i8 %n, 199
  br i1 %cmp199, label %ret199, label %check200

ret199:
  ret i8 141

check200:
  %cmp200 = icmp eq i8 %n, 200
  br i1 %cmp200, label %ret200, label %check201

ret200:
  ret i8 149

check201:
  %cmp201 = icmp eq i8 %n, 201
  br i1 %cmp201, label %ret201, label %check202

ret201:
  ret i8 34

check202:
  %cmp202 = icmp eq i8 %n, 202
  br i1 %cmp202, label %ret202, label %check203

ret202:
  ret i8 183

check203:
  %cmp203 = icmp eq i8 %n, 203
  br i1 %cmp203, label %ret203, label %check204

ret203:
  ret i8 217

check204:
  %cmp204 = icmp eq i8 %n, 204
  br i1 %cmp204, label %ret204, label %check205

ret204:
  ret i8 144

check205:
  %cmp205 = icmp eq i8 %n, 205
  br i1 %cmp205, label %ret205, label %check206

ret205:
  ret i8 105

check206:
  %cmp206 = icmp eq i8 %n, 206
  br i1 %cmp206, label %ret206, label %check207

ret206:
  ret i8 249

check207:
  %cmp207 = icmp eq i8 %n, 207
  br i1 %cmp207, label %ret207, label %check208

ret207:
  ret i8 98

check208:
  %cmp208 = icmp eq i8 %n, 208
  br i1 %cmp208, label %ret208, label %check209

ret208:
  ret i8 91

check209:
  %cmp209 = icmp eq i8 %n, 209
  br i1 %cmp209, label %ret209, label %check210

ret209:
  ret i8 189

check210:
  %cmp210 = icmp eq i8 %n, 210
  br i1 %cmp210, label %ret210, label %check211

ret210:
  ret i8 24

check211:
  %cmp211 = icmp eq i8 %n, 211
  br i1 %cmp211, label %ret211, label %check212

ret211:
  ret i8 213

check212:
  %cmp212 = icmp eq i8 %n, 212
  br i1 %cmp212, label %ret212, label %check213

ret212:
  ret i8 237

check213:
  %cmp213 = icmp eq i8 %n, 213
  br i1 %cmp213, label %ret213, label %check214

ret213:
  ret i8 194

check214:
  %cmp214 = icmp eq i8 %n, 214
  br i1 %cmp214, label %ret214, label %check215

ret214:
  ret i8 175

check215:
  %cmp215 = icmp eq i8 %n, 215
  br i1 %cmp215, label %ret215, label %check216

ret215:
  ret i8 113

check216:
  %cmp216 = icmp eq i8 %n, 216
  br i1 %cmp216, label %ret216, label %check217

ret216:
  ret i8 32

check217:
  %cmp217 = icmp eq i8 %n, 217
  br i1 %cmp217, label %ret217, label %check218

ret217:
  ret i8 145

check218:
  %cmp218 = icmp eq i8 %n, 218
  br i1 %cmp218, label %ret218, label %check219

ret218:
  ret i8 177

check219:
  %cmp219 = icmp eq i8 %n, 219
  br i1 %cmp219, label %ret219, label %check220

ret219:
  ret i8 66

check220:
  %cmp220 = icmp eq i8 %n, 220
  br i1 %cmp220, label %ret220, label %check221

ret220:
  ret i8 243

check221:
  %cmp221 = icmp eq i8 %n, 221
  br i1 %cmp221, label %ret221, label %check222

ret221:
  ret i8 53

check222:
  %cmp222 = icmp eq i8 %n, 222
  br i1 %cmp222, label %ret222, label %check223

ret222:
  ret i8 40

check223:
  %cmp223 = icmp eq i8 %n, 223
  br i1 %cmp223, label %ret223, label %check224

ret223:
  ret i8 93

check224:
  %cmp224 = icmp eq i8 %n, 224
  br i1 %cmp224, label %ret224, label %check225

ret224:
  ret i8 133

check225:
  %cmp225 = icmp eq i8 %n, 225
  br i1 %cmp225, label %ret225, label %check226

ret225:
  ret i8 226

check226:
  %cmp226 = icmp eq i8 %n, 226
  br i1 %cmp226, label %ret226, label %check227

ret226:
  ret i8 103

check227:
  %cmp227 = icmp eq i8 %n, 227
  br i1 %cmp227, label %ret227, label %check228

ret227:
  ret i8 73

check228:
  %cmp228 = icmp eq i8 %n, 228
  br i1 %cmp228, label %ret228, label %check229

ret228:
  ret i8 176

check229:
  %cmp229 = icmp eq i8 %n, 229
  br i1 %cmp229, label %ret229, label %check230

ret229:
  ret i8 249

check230:
  %cmp230 = icmp eq i8 %n, 230
  br i1 %cmp230, label %ret230, label %check231

ret230:
  ret i8 169

check231:
  %cmp231 = icmp eq i8 %n, 231
  br i1 %cmp231, label %ret231, label %check232

ret231:
  ret i8 162

check232:
  %cmp232 = icmp eq i8 %n, 232
  br i1 %cmp232, label %ret232, label %check233

ret232:
  ret i8 75

check233:
  %cmp233 = icmp eq i8 %n, 233
  br i1 %cmp233, label %ret233, label %check234

ret233:
  ret i8 237

check234:
  %cmp234 = icmp eq i8 %n, 234
  br i1 %cmp234, label %ret234, label %check235

ret234:
  ret i8 56

check235:
  %cmp235 = icmp eq i8 %n, 235
  br i1 %cmp235, label %ret235, label %check236

ret235:
  ret i8 37

check236:
  %cmp236 = icmp eq i8 %n, 236
  br i1 %cmp236, label %ret236, label %check237

ret236:
  ret i8 93

check237:
  %cmp237 = icmp eq i8 %n, 237
  br i1 %cmp237, label %ret237, label %check238

ret237:
  ret i8 130

check238:
  %cmp238 = icmp eq i8 %n, 238
  br i1 %cmp238, label %ret238, label %check239

ret238:
  ret i8 223

check239:
  %cmp239 = icmp eq i8 %n, 239
  br i1 %cmp239, label %ret239, label %check240

ret239:
  ret i8 97

check240:
  %cmp240 = icmp eq i8 %n, 240
  br i1 %cmp240, label %ret240, label %check241

ret240:
  ret i8 64

check241:
  %cmp241 = icmp eq i8 %n, 241
  br i1 %cmp241, label %ret241, label %check242

ret241:
  ret i8 161

check242:
  %cmp242 = icmp eq i8 %n, 242
  br i1 %cmp242, label %ret242, label %check243

ret242:
  ret i8 225

check243:
  %cmp243 = icmp eq i8 %n, 243
  br i1 %cmp243, label %ret243, label %check244

ret243:
  ret i8 130

check244:
  %cmp244 = icmp eq i8 %n, 244
  br i1 %cmp244, label %ret244, label %check245

ret244:
  ret i8 99

check245:
  %cmp245 = icmp eq i8 %n, 245
  br i1 %cmp245, label %ret245, label %check246

ret245:
  ret i8 229

check246:
  %cmp246 = icmp eq i8 %n, 246
  br i1 %cmp246, label %ret246, label %check247

ret246:
  ret i8 72

check247:
  %cmp247 = icmp eq i8 %n, 247
  br i1 %cmp247, label %ret247, label %check248

ret247:
  ret i8 45

check248:
  %cmp248 = icmp eq i8 %n, 248
  br i1 %cmp248, label %ret248, label %check249

ret248:
  ret i8 117

check249:
  %cmp249 = icmp eq i8 %n, 249
  br i1 %cmp249, label %ret249, label %check250

ret249:
  ret i8 162

check250:
  %cmp250 = icmp eq i8 %n, 250
  br i1 %cmp250, label %ret250, label %check251

ret250:
  ret i8 23

check251:
  %cmp251 = icmp eq i8 %n, 251
  br i1 %cmp251, label %ret251, label %check252

ret251:
  ret i8 185

check252:
  %cmp252 = icmp eq i8 %n, 252
  br i1 %cmp252, label %ret252, label %check253

ret252:
  ret i8 208

check253:
  %cmp253 = icmp eq i8 %n, 253
  br i1 %cmp253, label %ret253, label %check254

ret253:
  ret i8 137

check254:
  %cmp254 = icmp eq i8 %n, 254
  br i1 %cmp254, label %ret254, label %check255

ret254:
  ret i8 89

check255:
  ret i8 226
}
