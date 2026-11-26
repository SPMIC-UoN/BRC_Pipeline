#!/bin/bash
# Last update: 26/11/2026

# Authors: Stefan Pszczolkowski, Ali-Reza Mohammadi-Nejad, & Stamatios N Sotiropoulos
#
# Copyright 2018 University of Nottingham
#
# Builds the combined ASL<->standard space warps. CBF in standard space is produced by oxford_asl;
# this script resamples the partial volume corrected GM/WM CBF maps (mLTS or BASIL), if any.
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

################################################## OPTION PARSING #####################################################

# parse arguments
WD=`getopt1 "--workingdir" $@`
PVCFolder=`getopt1 "--pvcfolder" $@`
PartialVolumeCorrection=`getopt1 "--pvcmethod" $@`
oxaslFolder=`getopt1 "--oxaslfolder" $@`
NameOfaslMRI=`getopt1 "--aslname" $@`
T1w2StdImage=`getopt1 "--t12std" $@`
aslMRI2strInputTransform=`getopt1 "--iwarp" $@`
aslMRI2StandardOutputTransform=`getopt1 "--outasl2stdtrans" $@`
Standard2aslMRIOutputTransform=`getopt1 "--outstd2asltrans" $@`
LogFile=`getopt1 "--logfile" $@`

log_SetPath "${LogFile}"

log_Msg 3 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
log_Msg 3 "+                                                                        +"
log_Msg 3 "+                   START: Standard space transformations                +"
log_Msg 3 "+                                                                        +"
log_Msg 3 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"

log_Msg 2 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
log_Msg 2 "WD:$WD"
log_Msg 2 "PVCFolder:$PVCFolder"
log_Msg 2 "PartialVolumeCorrection:$PartialVolumeCorrection"
log_Msg 2 "oxaslFolder:$oxaslFolder"
log_Msg 2 "NameOfaslMRI:$NameOfaslMRI"
log_Msg 2 "T1w2StdImage:$T1w2StdImage"
log_Msg 2 "aslMRI2strInputTransform:$aslMRI2strInputTransform"
log_Msg 2 "aslMRI2StandardOutputTransform:$aslMRI2StandardOutputTransform"
log_Msg 2 "Standard2aslMRIOutputTransform:$Standard2aslMRIOutputTransform"
log_Msg 2 "LogFile:$LogFile"
log_Msg 2 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"

########################################## DO WORK ##########################################

# Same template as used for the oxford_asl standard space output
STD_template=$FSLDIR/data/standard/MNI152_T1_2mm
CBFnative=${oxaslFolder}/native_space/perfusion_calib

$FSLDIR/bin/convertwarp --ref=${STD_template} \
                        --warp1=${T1w2StdImage} \
                        --premat=${WD}/${aslMRI2strInputTransform} \
                        --out=${WD}/${aslMRI2StandardOutputTransform}

$FSLDIR/bin/invwarp -w ${WD}/${aslMRI2StandardOutputTransform} \
                    -o ${WD}/${Standard2aslMRIOutputTransform} \
                    -r ${CBFnative}

if [ ! $PartialVolumeCorrection = "NONE" ] ; then
    $FSLDIR/bin/applywarp -i ${PVCFolder}/${NameOfaslMRI}_pvc_gm \
                          -r ${STD_template} \
                          -w ${WD}/${aslMRI2StandardOutputTransform} \
                          -o ${PVCFolder}/${NameOfaslMRI}2std_pvc_gm

    $FSLDIR/bin/applywarp -i ${PVCFolder}/${NameOfaslMRI}_pvc_wm \
                          -r ${STD_template} \
                          -w ${WD}/${aslMRI2StandardOutputTransform} \
                          -o ${PVCFolder}/${NameOfaslMRI}2std_pvc_wm
fi

log_Msg 3 ""
log_Msg 3 "                  END: Standard space transformations"
log_Msg 3 "                    END: `date`"
log_Msg 3 "=========================================================================="
log_Msg 3 "                             ===============                              "
