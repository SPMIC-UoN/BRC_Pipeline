#!/bin/bash
# Last update: 26/11/2026

# Authors: Stefan Pszczolkowski, Ali-Reza Mohammadi-Nejad, & Stamatios N Sotiropoulos
#
# Copyright 2018 University of Nottingham
#
# The ASL to T1 registration itself (initial + BBR) is performed by oxford_asl. This script collects
# the resulting transformation, computes its inverse and, when mLTS partial volume correction is
# requested, resamples the T1 GM/WM partial volume estimates into ASL space.
#
set -e

source $BRC_GLOBAL_SCR/log.shlib  # Logging related functions

# function for parsing options
getopt1()
{
    local sopt="$1"
    shift 1
    local fn
    for fn in "$@" ; do
        case "$fn" in
            "${sopt}"=*) printf '%s\n' "${fn#*=}"; return 0 ;;
        esac
    done
}

# parse arguments
WD=`getopt1 "--workingdir" $@`
oxaslFolder=`getopt1 "--oxaslfolder" $@`
NameOfaslMRI=`getopt1 "--aslname" $@`
WMpve=`getopt1 "--wmpve" $@`
GMpve=`getopt1 "--gmpve" $@`
PartialVolumeCorrection=`getopt1 "--pvcmethod" $@`
superlevel=`getopt1 "--superlevel" $@`
aslMRI2strOutputTransform=`getopt1 "--owarp" $@`
str2aslMRIOutputTransform=`getopt1 "--oinwarp" $@`
LogFile=`getopt1 "--logfile" $@`

log_SetPath "${LogFile}"

log_Msg 3 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
log_Msg 3 "+                                                                        +"
log_Msg 3 "+                   START: ASL to T1 transformations                     +"
log_Msg 3 "+                                                                        +"
log_Msg 3 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"

log_Msg 2 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
log_Msg 2 "WD:$WD"
log_Msg 2 "oxaslFolder:$oxaslFolder"
log_Msg 2 "NameOfaslMRI:$NameOfaslMRI"
log_Msg 2 "WMpve:$WMpve"
log_Msg 2 "GMpve:$GMpve"
log_Msg 2 "PartialVolumeCorrection:$PartialVolumeCorrection"
log_Msg 2 "superlevel:$superlevel"
log_Msg 2 "aslMRI2strOutputTransform:$aslMRI2strOutputTransform"
log_Msg 2 "str2aslMRIOutputTransform:$str2aslMRIOutputTransform"
log_Msg 2 "LogFile:$LogFile"
log_Msg 2 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"

########################################## DO WORK ##########################################

CBFnative=${oxaslFolder}/native_space/perfusion_calib

cp ${oxaslFolder}/native_space/asl2struct.mat ${WD}/${aslMRI2strOutputTransform}

$FSLDIR/bin/convert_xfm -omat ${WD}/${str2aslMRIOutputTransform} \
                        -inverse ${WD}/${aslMRI2strOutputTransform}

if [ $PartialVolumeCorrection = "MLTS" ] ; then
    log_Msg 3 "Resampling T1 partial volume estimates to ASL space"

    $FSLDIR/bin/applywarp -i ${GMpve} \
                          -r ${CBFnative} \
                          -o ${WD}/T1_pve_GM_${NameOfaslMRI} \
                          --premat=${WD}/${str2aslMRIOutputTransform} \
                          --super \
                          --superlevel=${superlevel} \
                          --interp=spline

    $FSLDIR/bin/applywarp -i ${WMpve} \
                          -r ${CBFnative} \
                          -o ${WD}/T1_pve_WM_${NameOfaslMRI} \
                          --premat=${WD}/${str2aslMRIOutputTransform} \
                          --super \
                          --superlevel=${superlevel} \
                          --interp=spline
fi

log_Msg 3 ""
log_Msg 3 "                     END: ASL to T1 transformations"
log_Msg 3 "                    END: `date`"
log_Msg 3 "=========================================================================="
log_Msg 3 "                             ===============                              "
