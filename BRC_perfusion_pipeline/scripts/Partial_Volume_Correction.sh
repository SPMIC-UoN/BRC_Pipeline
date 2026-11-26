#!/bin/bash
# Last update: 26/11/2026

# Authors: Stefan Pszczolkowski, Ali-Reza Mohammadi-Nejad, & Stamatios N Sotiropoulos
#
# Copyright 2020 University of Nottingham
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
oxaslFolder=`getopt1 "--oxaslfolder" $@`
NameOfaslMRI=`getopt1 "--aslname" $@`
PartialVolumeCorrection=`getopt1 "--pvcmethod" $@`
regFolder=`getopt1 "--regfolder" $@`
LogFile=`getopt1 "--logfile" $@`

log_SetPath "${LogFile}"

log_Msg 3 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
log_Msg 3 "+                                                                        +"
log_Msg 3 "+                START: Partial Volume Correction                        +"
log_Msg 3 "+                                                                        +"
log_Msg 3 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"

log_Msg 2 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"
log_Msg 2 "WD:$WD"
log_Msg 2 "oxaslFolder:$oxaslFolder"
log_Msg 2 "NameOfaslMRI:$NameOfaslMRI"
log_Msg 2 "PartialVolumeCorrection:$PartialVolumeCorrection"
log_Msg 2 "regFolder:$regFolder"
log_Msg 2 "LogFile:$LogFile"
log_Msg 2 "++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++++"

########################################## DO WORK ##########################################

case $PartialVolumeCorrection in

    NONE)
        ;;

    BASIL)
        # BASIL partial volume correction is performed within oxford_asl. Collect the GM/WM CBF maps,
        # masked to voxels containing the respective tissue (as the mLTS outputs are), so that both
        # methods produce the same outputs and go through the same standard space resampling.
        log_Msg 3 "Collecting BASIL partial volume corrected CBF from oxford_asl"
        $FSLDIR/bin/imcp ${oxaslFolder}/native_space/pvcorr/perfusion_calib_masked ${WD}/${NameOfaslMRI}_pvc_gm
        $FSLDIR/bin/imcp ${oxaslFolder}/native_space/pvcorr/perfusion_wm_calib_masked ${WD}/${NameOfaslMRI}_pvc_wm
        ;;

    MLTS)
        if [ ${CLUSTER_MODE} = "YES" ] ; then
            module load brcpython-img
        else
            module load brcpython
        fi

        if [ $FSLOUTPUTTYPE = "NIFTI" ] ; then
            ext=".nii"
        else
            ext=".nii.gz"
        fi

        # copy the quantified CBF map so that its file extension follows FSLOUTPUTTYPE
        $FSLDIR/bin/fslmaths ${oxaslFolder}/native_space/perfusion_calib ${WD}/${NameOfaslMRI}_CBF

        log_Msg 3 "Performing Modified Partial Least Squares partial volume correction"
        # perform PVC based on published algorithm (Liang et al, DOI: 10.1002/mrm.24279)
        python ${BRC_PMRI_SCR}/mlts_partial_volume_correction.py --nifti-input ${WD}/${NameOfaslMRI}_CBF${ext} \
                                                                --nifti-pve-gm ${regFolder}/T1_pve_GM_${NameOfaslMRI}${ext} \
                                                                --nifti-pve-wm ${regFolder}/T1_pve_WM_${NameOfaslMRI}${ext} \
                                                                --nifti-output-gm ${WD}/${NameOfaslMRI}_pvc_gm${ext} \
                                                                --nifti-output-wm ${WD}/${NameOfaslMRI}_pvc_wm${ext}
        ;;
esac

log_Msg 3 ""
log_Msg 3 "                    END: Partial Volume Correction"
log_Msg 3 "                    END: `date`"
log_Msg 3 "=========================================================================="
log_Msg 3 "                             ===============                              "

